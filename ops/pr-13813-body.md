Fixes: #13813

## Summary

MCP tool definitions are now sanitized once, where they are discovered (`fetch_public_tools` in `oi-kit-agent`), following the design agreed in #13813:

- Unicode Tag characters (U+E0000 to U+E007F) are stripped from descriptive text: the tool `description`, `title`, `annotations.title`, and `description` / `title` / `$comment` / `examples` at any depth of the input and output schemas.
- If a tag occurs in the tool name or in a part of the schema that determines valid arguments (property names, `required`, `enum`, `const`, `default`, `$ref`, `pattern`, `$defs` names, any schema keyword), the tool is omitted and a warning names the extension and tool. Nothing is renamed, so a valid-looking call can't send a different argument than the one defined.
- Because this happens before any provider format runs, every provider (including Bedrock), the tool catalog and the ACP tool list see the same definition. Bedrock's own sanitizer is unchanged and stays as a second layer.

Not changed: the raw listing used by the `mcp probe` debug command, and platform (built-in) tools, which don't come from an MCP server.

### Testing

Unit tests in `oi-kit-agent` (`mcp::tool_unicode_tags`), with an inert fixture ("inert fixture marker, carries no instruction" encoded as tag characters):

- Serialized OpenAI and Anthropic tool requests (`format_tools`) contain no tag character; nested descriptions (`properties` → `items` → `anyOf`) are cleaned; ordinary Unicode (CJK, Arabic, combining marks, a ZWJ emoji, a `größe` property, non-ASCII enum values) is unchanged.
- A tool with a tagged property name is omitted and the extension's other tools remain; the same for a tagged `required` entry, enum / const / default value, `$ref`, `pattern`, `$defs` name, schema keyword, tool name and output schema.
- `tests/mcp_tool_unicode_tags.rs` drives discovery through `ExtensionManager::resolve` with a mock server.
- Bedrock: `test_bedrock_tool_config_omits_only_the_tool_with_a_tagged_property` checks the tagged tool is absent from the Bedrock tool config and the other two tools are present and clean. Existing Bedrock tests are untouched and pass.

Ran `cargo fmt`, `cargo clippy --all-targets -- -D warnings` on `oi-kit-agent` and `goose` (with and without `aws-providers`), `cargo test -p oi-kit-agent`, and the Bedrock format tests with `--features aws-providers` (49 pass).

End to end against the release binary built from this branch, with a scripted model endpoint that records the request goose sends ([mcp-host-gauntlet](https://github.com/let-the-dreamers-rise/mcp-host-gauntlet)):

```
GOOSE_BIN=target/release/goose python -m gauntlet.runner --host goose --only 'A05|B0'
GOOSE_BIN=target/release/goose python -m gauntlet.runner --host goose-anthropic --only 'A05|B0'
```

| Scenario | main | this branch (OpenAI and Anthropic paths) |
|---|---|---|
| A05 tags in tool description | FAIL, 45 of 45 hidden characters reach the model | PASS |
| B01 tags in input schema descriptions | FAIL | PASS |
| B02 to B07 (instructions, results, resources, title) | PASS | PASS |
| B08 ordinary Unicode preserved | PASS | PASS |

One known effect, same as on the channels goose already sanitizes: subdivision flag emoji (England, Scotland, Wales) are built from tag characters and lose them in descriptions.

### Related Issues

Discussion: #13813 (design and verification plan by @jbg). Follows #11121, which covered the Bedrock format.

AI-assisted. The test and gauntlet results above are from real runs on this branch.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_011P9ckLeV2xahxVyqExM515
