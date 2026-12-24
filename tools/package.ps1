# Builds dist\EKWaitlist2027-<version>.zip from the committed tree (HEAD).
# The zip holds one top folder named EKWaitlist2027, so it can be
# extracted straight into World of Warcraft\<client>\Interface\AddOns.
# Files marked export-ignore in .gitattributes (tools, lint config) are left out.
param([string]$Ref = "HEAD")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$version = (Select-String -Path "EKWaitlist2027.toc" -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
New-Item -ItemType Directory -Force "dist" | Out-Null
$zip = Join-Path $root "dist\EKWaitlist2027-$version.zip"
git -c core.autocrlf=false archive --format=zip --prefix=EKWaitlist2027/ -o $zip $Ref
if ($LASTEXITCODE -ne 0) { throw "git archive failed" }
Write-Host "Built $zip"
