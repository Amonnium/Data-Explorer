$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

function Fail([string]$Message) {
    Write-Error $Message
    exit 1
}

function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    & git @Arguments
    if ($LASTEXITCODE -ne 0) {
        Fail "Git failed: git $($Arguments -join ' ')"
    }
}

$gitRootOutput = (& git rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($gitRootOutput)) {
    Fail "This script must be run inside a Git repository."
}

$packagePath = Join-Path $PSScriptRoot "package.json"
if (-not (Test-Path -LiteralPath $packagePath -PathType Leaf)) {
    Fail "package.json was not found at $packagePath"
}

$newVersion = Read-Host "Enter the new package version (SemVer)"
$newVersion = $newVersion.Trim()

$semVerPattern = '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*)(?:\.(?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*))*))?(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$'
if ($newVersion -notmatch $semVerPattern) {
    Fail "Invalid SemVer version '$newVersion'. Use MAJOR.MINOR.PATCH, with optional -prerelease and +build metadata."
}

$packageText = Get-Content -LiteralPath $packagePath -Raw
try {
    $null = $packageText | ConvertFrom-Json
}
catch {
    Fail "package.json contains invalid JSON: $($_.Exception.Message)"
}

$versionPattern = '("version"\s*:\s*")[^"]*(")'
if ($packageText -notmatch $versionPattern) {
    Fail "package.json does not contain a valid top-level version field."
}

$packageText = [regex]::Replace(
    $packageText,
    $versionPattern,
    '${1}' + $newVersion + '${2}',
    [Text.RegularExpressions.RegexOptions]::None
)
Set-Content -LiteralPath $packagePath -Value $packageText -NoNewline -Encoding utf8

$commitMessage = Read-Host "Enter the commit message"
$commitMessage = $commitMessage.Trim()
if ([string]::IsNullOrWhiteSpace($commitMessage)) {
    Fail "A commit message is required."
}

Invoke-Git -Arguments @("add", "--all")
Invoke-Git -Arguments @("commit", "-m", $commitMessage)

$branch = (& git branch --show-current).Trim()
if ([string]::IsNullOrWhiteSpace($branch)) {
    Fail "Cannot determine the current branch. Push cancelled."
}

Invoke-Git -Arguments @("push", "origin", $branch)

$tagInput = Read-Host "Enter the tag name or suffix (must contain a number)"
$tagInput = $tagInput.Trim()
if ([string]::IsNullOrWhiteSpace($tagInput)) {
    Fail "A tag name is required."
}
if ($tagInput -match '\s') {
    Fail "Tag names cannot contain whitespace."
}
if ($tagInput -notmatch '\d') {
    Fail "The tag name must contain a number."
}

$tagName = if ($tagInput.StartsWith("v", [StringComparison]::OrdinalIgnoreCase)) {
    "v" + $tagInput.Substring(1)
} else {
    "v" + $tagInput
}

& git check-ref-format "refs/tags/$tagName"
if ($LASTEXITCODE -ne 0) {
    Fail "Invalid Git tag name '$tagName'."
}

$existingTag = (& git rev-parse --verify --quiet "refs/tags/$tagName")
if ($LASTEXITCODE -eq 0) {
    Fail "Tag '$tagName' already exists."
}

Invoke-Git -Arguments @("tag", $tagName, "HEAD")
Invoke-Git -Arguments @("push", "origin", "refs/tags/$tagName")

Write-Host "Updated package.json to $newVersion."
Write-Host "Committed and pushed branch '$branch'."
Write-Host "Created and pushed tag '$tagName' at the last commit."
