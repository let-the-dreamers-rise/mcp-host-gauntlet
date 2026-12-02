# Opens the pull request for aaif-goose/goose #13813 from your fork's branch. Safe to re-run: skips if the PR already exists.
$ErrorActionPreference = 'Stop'
gh auth status | Out-Null
$me = gh api user --jq .login
$head = "${me}:fix/sanitize-mcp-tool-definitions"
$existing = gh api "repos/aaif-goose/goose/pulls?head=$head&state=all" --jq '.[].html_url'
if ($existing) { Write-Host "PR already exists: $existing"; return }
$f = [IO.Path]::GetTempFileName()
Invoke-RestMethod "https://raw.githubusercontent.com/let-the-dreamers-rise/mcp-host-gauntlet/ops/ops/pr-13813-body.md" -OutFile $f
gh pr create -R aaif-goose/goose --base main --head $head --title "fix(security): sanitize Unicode tags in MCP tool definitions at discovery" --body-file $f
Remove-Item $f
Write-Host "DONE"
