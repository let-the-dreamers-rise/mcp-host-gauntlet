# Forks aaif-goose/goose to your account (needed for the PR branch) and posts the short "I'll open the PR" comment on #13813.
# Safe to re-run: the fork step is a no-op if it exists, and the comment is posted only once.
$ErrorActionPreference = 'Stop'
gh auth status | Out-Null
$me = gh api user --jq .login
$ErrorActionPreference = 'Continue'
gh repo fork aaif-goose/goose --clone=false
$ErrorActionPreference = 'Stop'
gh api "repos/$me/goose" --jq .full_name
$body = @'
Thanks @jbg, that settles the design. @four1er, I have it implemented to this spec with the tests listed above, so I'll open the PR today unless you already have a branch up; if you do, say so and I'll review yours instead. Either way I'd welcome your review.

@jbg, if the issue isn't on the board as Ready yet, could you move it so the PR passes the issues-first check?
'@
$rows = gh api "repos/aaif-goose/goose/issues/13813/comments" --paginate --jq '.[] | [.user.login, .body] | @tsv'
$mine = $rows | Where-Object { $_.StartsWith("$me`t") }
if (($mine -join "`n") -match "open the PR today") { Write-Host "claim comment already posted, skipped" }
else {
  $f = [IO.Path]::GetTempFileName()
  [IO.File]::WriteAllText($f, $body)
  gh issue comment 13813 -R aaif-goose/goose --body-file $f
  Remove-Item $f
}
Write-Host "DONE - fork: $me/goose"
