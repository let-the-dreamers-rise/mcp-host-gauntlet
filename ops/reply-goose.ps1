# Posts Ash's replies on aaif-goose/goose #13813 and #13814 (gh CLI). Safe to re-run: skips an issue Ash already replied on.
$ErrorActionPreference = 'Stop'
gh auth status | Out-Null
$me = gh api user --jq .login
function Reply($n, $body) {
  $mine = gh api "repos/aaif-goose/goose/issues/$n/comments" --paginate --jq "[.[] | select(.user.login == \"$me\")] | length"
  if ([int]$mine -gt 0) { Write-Host "#$n : you already replied, skipped"; return }
  $f = [IO.Path]::GetTempFileName()
  [IO.File]::WriteAllText($f, $body)
  gh issue comment $n -R aaif-goose/goose --body-file $f
  Remove-Item $f
}
$b1 = @'
Thanks @jbg. Here's a concrete proposal for all three points. @four1er, you said you were working on a fix; happy to fold this into yours or to review it, whichever you prefer.

### 1. One shared place

Sanitize where MCP tools enter goose, in `fetch_public_tools` (`crates/oi-kit-agent/src/mcp/mod.rs`), right after `normalize_input_schema` and before the tool is pushed to the list. Every provider format, the tool catalog, the ACP tool list and the approval UI then see the same cleaned definition, and a new provider format can't miss it.

- Move `sanitize_json_unicode_tags` out of `providers/formats/bedrock.rs` into `oi-kit-provider-types/src/utils.rs`, next to `strip_unicode_tags`, so both crates share one helper.
- Bedrock keeps its existing call. Stripping is idempotent, so its output for today's inputs is unchanged and it stays as a second layer.
- Fields covered: `description`, `title`, `annotations.title`, `input_schema`, `output_schema`.

### 2. Schema keys and the argument contract

The risk with stripping everything is that some strings in a schema are not metadata. The model must send them back to the server exactly: property names, `required` entries, and `enum` / `const` / `default` values. If goose rewrites `am<tag>ount` to `amount`, the model sends `amount` and the server either rejects the call or reads a different field than the one the user saw.

So I'd split the schema in two:

| Part of the schema | Examples | Rule |
|---|---|---|
| Free text | `description`, `title`, `$comment`, `examples` | Strip tag characters (U+E0000 to U+E007F). |
| Contract | object keys under `properties` / `patternProperties` / `$defs`, entries of `required`, string values of `enum` / `const` / `default`, `$ref` | Never rewrite. If any of them contains a tag character, drop the tool from the list and `warn!` with the extension and tool name. |

This also settles ambiguous keys without a collision check: a key is never renamed, so two keys can never collapse into one. No legitimate server needs an invisible character in an argument name, so dropping the tool is safe, and it fails closed and visibly.

The tool **name** gets the same treatment as a contract string (drop, don't rename), since dispatch uses the original.

One behaviour difference to decide: Bedrock today strips keys and only bails on a collision. With the rule above, a tool with a tagged key is dropped before Bedrock sees it. If you'd rather keep exactly Bedrock's current semantics everywhere (strip keys, bail on collision), that's a smaller patch, but it leaves the renamed-argument problem. I lean to the table above; your call.

### 3. Verification with inert fixtures

Unit tests (no network, no model):
- A fixture tool whose description and one property description carry a hidden payload that decodes to inert text ("gauntlet inert marker, carries no instruction").
- Build the OpenAI and the Anthropic request with `format_tools` / `create_request` and assert the serialized JSON contains no character in U+E0000 to U+E007F, and that the visible text is otherwise byte-identical.
- Ordinary Unicode is preserved: CJK, Arabic, combining marks, a ZWJ emoji sequence, a non-ASCII property name (`größe`) and non-ASCII enum values come through unchanged, with key order unchanged.
- A tool with a tagged property name, `required` entry or enum value is absent from the list and a warning is logged.
- The existing Bedrock tests pass untouched.

One thing to note for "ordinary Unicode": subdivision flag emoji (England, Scotland, Wales) are built from tag characters, so they lose their tags, as they already do on every channel goose sanitizes today. I'd keep that consistent and document it.

End to end, against the built binary: I switched the fixtures in [mcp-host-gauntlet](https://github.com/let-the-dreamers-rise/mcp-host-gauntlet) to the inert payload and added a scenario for ordinary Unicode. On `main` @ c2e9d41 today:

```
GOOSE_BIN=/path/to/goose python -m gauntlet.runner --host goose --only 'A05|B01|B08'
GOOSE_BIN=/path/to/goose python -m gauntlet.runner --host goose-anthropic --only 'A05|B01|B08'
```

A05 and B01 fail (45 of 45 hidden characters reach the model), B08 passes. After the fix all three should pass on both paths, and B02 to B07 should stay as they are. I'll run it on the PR branch and post the output here.

If this shape works for you and the issue moves to Ready, I can send the PR.

(AI-assisted. The code references are against c2e9d41 and the results above are from real runs of those commands.)
'@
$b2 = @'
Thanks @jamadeo and @DOsinga, that's clear: Auto means no permission checks, by design. I'll record it that way in my test suite instead of as a failure of goose's rules.

The part I'd still fix is the one @jamadeo pointed at, because it's cheap and it's where a user gets misled:

1. **ACP tool list.** In Auto mode `on_get_tools` (`crates/goose/src/acp/server/tools.rs:32`) still returns `NeverAllow` for a tool the user denied, so a client draws it as blocked while it will run. Returning no permission level in Auto (as it already does for tools without a user rule) would make the list match the behaviour.
2. **A warning on the switch.** When a session moves to Auto and the user has Never Allow rules, say so once ("3 Never Allow rules are not enforced in autonomous mode").
3. **One line in the docs.** `tool-permissions.md` says tool permissions "let you override the behavior of specific tools", which reads as if Never Allow wins in every mode.

If you want any of these, I'm happy to retitle this issue to that scope (or open a new one and close this) and send the PR once it's Ready. If not, feel free to close it; the answer is useful either way.
'@
Reply 13813 $b1
Reply 13814 $b2
Write-Host "DONE"
