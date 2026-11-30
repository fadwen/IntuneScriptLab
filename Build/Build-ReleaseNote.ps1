#Requires -Version 5.1

<#
.SYNOPSIS
    Builds the GitHub release notes of the manifest's version from CHANGELOG.md.

.DESCRIPTION
    Reads ModuleVersion and ProjectUri from IntuneScriptLab.psd1, finds the '## [<version>]'
    section of CHANGELOG.md and returns the release notes made from it: a line that updates the
    module, the section's text, and a link to the CHANGELOG.md of the version's tag. The section
    runs from its heading to the next '## [' heading or the end of the file.

    The release workflow writes the notes to a file and creates the tag's GitHub release from it.
    Build/Publish-Module.ps1 calls this script without -Path before it stages anything, so the
    release rehearsal of every pull request fails when the section is missing or empty, and the
    release itself fails before the Gallery upload, which cannot be undone, rather than after it.

    The script fails when the manifest has no ModuleVersion or ProjectUri, when CHANGELOG.md has no
    section for the version, and when that section is empty.

.PARAMETER Path
    The file to write the notes to, as UTF-8 without a byte order mark and with LF line endings.
    Left out, nothing is written and the notes are only returned. The folder must exist.

.PARAMETER ModuleRoot
    The repository root, which is the module root and holds IntuneScriptLab.psd1 and
    CHANGELOG.md. Defaults to the parent of the folder that holds this script.

.EXAMPLE
    ./Build/Build-ReleaseNote.ps1

    Returns the release notes of the manifest's version and writes no file.

.EXAMPLE
    ./Build/Build-ReleaseNote.ps1 -Path ./release-notes.md

    Writes the notes to release-notes.md, as the release workflow does, and returns them.

.INPUTS
    None.

.OUTPUTS
    IntuneScriptLab.Build.ReleaseNote. Module, Version, Tag, Title, Text and Path, which is the
    full path of the file written, or $null when -Path was left out.
#>
[CmdletBinding()]
[OutputType('IntuneScriptLab.Build.ReleaseNote')]
param(
    [Parameter()]
    [string]$Path,

    [Parameter()]
    [string]$ModuleRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Windows PowerShell 5.1 has no $PSScriptRoot while it binds the parameters, so the default is set here
if (-not $ModuleRoot) {
    $ModuleRoot = Split-Path -Path $PSScriptRoot -Parent
}
$rootPath = (Resolve-Path -LiteralPath $ModuleRoot).ProviderPath
$moduleName = 'IntuneScriptLab'

# Named rather than found: the root holds PSScriptAnalyzerSettings.psd1 as well, so a .psd1 there is
# not necessarily the manifest.
$manifestPath = Join-Path -Path $rootPath -ChildPath "$moduleName.psd1"
$manifestData = Import-PowerShellDataFile -LiteralPath $manifestPath
$version = [string]$manifestData['ModuleVersion']
if ([string]::IsNullOrWhiteSpace($version)) {
    throw "The manifest '$manifestPath' has no ModuleVersion."
}
$projectUri = $null
$privateData = $manifestData['PrivateData']
if ($privateData -is [hashtable] -and $privateData['PSData'] -is [hashtable]) {
    $projectUri = [string]$privateData['PSData']['ProjectUri']
}
if ([string]::IsNullOrWhiteSpace($projectUri)) {
    throw "The manifest '$manifestPath' has no PrivateData.PSData.ProjectUri to link the history to."
}

$changelogPath = Join-Path -Path $rootPath -ChildPath 'CHANGELOG.md'
$lines = [System.IO.File]::ReadAllLines($changelogPath, [System.Text.UTF8Encoding]::new($false))
$heading = '^' + [regex]::Escape("## [$version]")
$start = -1
for ($index = 0; $index -lt $lines.Count; $index++) {
    if ($lines[$index] -match $heading) {
        $start = $index
        break
    }
}
if ($start -lt 0) {
    throw "CHANGELOG.md has no '## [$version]' section to use as the release notes of $moduleName $version."
}
$end = $lines.Count
for ($index = $start + 1; $index -lt $lines.Count; $index++) {
    if ($lines[$index] -match '^## \[') {
        $end = $index
        break
    }
}
$section = ''
if ($end -gt $start + 1) {
    $section = ($lines[($start + 1)..($end - 1)] -join "`n").Trim()
}
if (-not $section) {
    throw "The '## [$version]' section of CHANGELOG.md is empty."
}

$fence = '```'
$history = '{0}/blob/v{1}/CHANGELOG.md' -f $projectUri.TrimEnd('/'), $version
$text = @(
    "${fence}powershell"
    "Update-PSResource $moduleName"
    $fence
    ''
    $section
    ''
    "Full history: [CHANGELOG.md]($history)"
) -join "`n"

$writtenPath = $null
if ($Path) {
    $writtenPath = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
    [System.IO.File]::WriteAllText($writtenPath, $text + "`n", [System.Text.UTF8Encoding]::new($false))
}

[PSCustomObject]@{
    PSTypeName = 'IntuneScriptLab.Build.ReleaseNote'
    Module = $moduleName
    Version = $version
    Tag = "v$version"
    Title = "$moduleName $version"
    Text = $text
    Path = $writtenPath
}
