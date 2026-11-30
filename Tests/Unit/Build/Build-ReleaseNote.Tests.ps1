#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.2.0' }

<#
    Build/Build-ReleaseNote.ps1, which builds the GitHub release notes of the manifest's version from
    CHANGELOG.md. It runs against small repository roots under TestDrive, a manifest and a changelog
    each, and once against this repository, whose current version must have its section: that is the
    check the release rehearsal makes on every pull request.
#>

BeforeAll {
    $repositoryRoot = Split-Path -Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) -Parent
    $script:RepositoryRoot = $repositoryRoot
    $buildFolder = Join-Path -Path $repositoryRoot -ChildPath 'Build'
    $script:Builder = Join-Path -Path $buildFolder -ChildPath 'Build-ReleaseNote.ps1'

    function script:New-ReleaseRoot {
        <#
        .SYNOPSIS
            Writes a manifest and a changelog to a new folder and returns its path.

        .DESCRIPTION
            Creates a folder under TestDrive with IntuneScriptLab.psd1, which holds the version and,
            unless left out, a ProjectUri, and CHANGELOG.md with the lines given. Other files can be
            added, such as a second .psd1 at the root.

        .PARAMETER Version
            The ModuleVersion of the manifest.

        .PARAMETER Changelog
            The lines of CHANGELOG.md.

        .PARAMETER NoProjectUri
            Leaves ProjectUri out of the manifest.

        .PARAMETER ExtraFile
            A hashtable of file name, relative to the folder, to the text of the file. These are
            written last, so one named IntuneScriptLab.psd1 replaces the manifest.

        .EXAMPLE
            New-ReleaseRoot -Version '1.2.0' -Changelog '## [1.2.0] - 2026-01-01', '', 'Text.'

            Returns the path of a folder whose changelog has a section for 1.2.0.

        .INPUTS
            None.

        .OUTPUTS
            System.String. The full path of the folder.
        #>
        [CmdletBinding()]
        [OutputType([string])]
        param(
            [Parameter(Mandatory)]
            [string]$Version,

            [Parameter(Mandatory)]
            [AllowEmptyString()]
            [string[]]$Changelog,

            [Parameter()]
            [switch]$NoProjectUri,

            [Parameter()]
            [hashtable]$ExtraFile = @{}
        )

        $folder = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $folder
        $uriLine = "            ProjectUri = 'https://github.com/example/IntuneScriptLab/'"
        if ($NoProjectUri) {
            $uriLine = ''
        }
        $manifestText = @(
            '@{'
            "    ModuleVersion = '$Version'"
            '    PrivateData = @{'
            '        PSData = @{'
            $uriLine
            '        }'
            '    }'
            '}'
        ) -join "`n"
        $encoding = [System.Text.UTF8Encoding]::new($false)
        $manifestPath = Join-Path -Path $folder -ChildPath 'IntuneScriptLab.psd1'
        [System.IO.File]::WriteAllText($manifestPath, $manifestText, $encoding)
        [System.IO.File]::WriteAllText(
            (Join-Path -Path $folder -ChildPath 'CHANGELOG.md'), ($Changelog -join "`n") + "`n", $encoding)
        foreach ($name in $ExtraFile.Keys) {
            $extraPath = Join-Path -Path $folder -ChildPath $name
            [System.IO.File]::WriteAllText($extraPath, $ExtraFile[$name], $encoding)
        }
        $folder
    }

    $script:Changelog = @(
        '# Changelog'
        ''
        '## [Unreleased]'
        ''
        '- Not released yet.'
        ''
        '## [1.2.0] - 2026-01-01'
        ''
        'The introduction.'
        ''
        '### Fixed'
        ''
        '- One fix.'
        ''
        '## [1.1.0] - 2025-12-01'
        ''
        '- Older.'
        ''
        '[1.2.0]: https://github.com/example/IntuneScriptLab/compare/v1.1.0...v1.2.0'
    )
}

Describe 'Build/Build-ReleaseNote.ps1' -Tag 'Unit', 'Build' {

    Context 'Core Functionality' {
        It 'Returns the section of the manifest version between its heading and the next one' {
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $script:Changelog

            $note = & $script:Builder -ModuleRoot $root

            $note | Should-HaveType 'IntuneScriptLab.Build.ReleaseNote'
            $note.Version | Should-Be '1.2.0'
            $note.Tag | Should-Be 'v1.2.0'
            $note.Title | Should-Be 'IntuneScriptLab 1.2.0'
            $note.Path | Should-BeNull
            $expected = @(
                '```powershell'
                'Update-PSResource IntuneScriptLab'
                '```'
                ''
                'The introduction.'
                ''
                '### Fixed'
                ''
                '- One fix.'
                ''
                ('Full history: [CHANGELOG.md](' +
                'https://github.com/example/IntuneScriptLab/blob/v1.2.0/CHANGELOG.md)')
            ) -join "`n"
            $note.Text | Should-Be $expected
        }

        It 'Reads the last section to the end of the file' {
            $root = New-ReleaseRoot -Version '1.1.0' -Changelog $script:Changelog

            $note = & $script:Builder -ModuleRoot $root

            $note.Text | Should-BeLikeString '*- Older.*'
            $note.Text | Should-NotBeLikeString '*One fix*'
        }

        It 'Writes the notes as UTF-8 without a byte order mark, with LF line endings' {
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $script:Changelog
            $target = Join-Path -Path $root -ChildPath 'release-notes.md'

            $note = & $script:Builder -ModuleRoot $root -Path $target

            $note.Path | Should-Be $target
            $bytes = [System.IO.File]::ReadAllBytes($target)
            $bytes[0] | Should-Be ([byte][char]'`')
            [System.IO.File]::ReadAllText($target) | Should-Be ($note.Text + "`n")
            [System.IO.File]::ReadAllText($target).Contains("`r") | Should-BeFalse
        }

        It 'Reads the manifest by name when the root holds another .psd1' {
            $extra = @{ 'PSScriptAnalyzerSettings.psd1' = "@{ IncludeDefaultRules = `$true }" }
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $script:Changelog -ExtraFile $extra

            $note = & $script:Builder -ModuleRoot $root

            $note.Tag | Should-Be 'v1.2.0'
        }

        It 'Finds the section of the version this repository declares' {
            $manifestPath = Join-Path -Path $script:RepositoryRoot -ChildPath 'IntuneScriptLab.psd1'
            $declared = (Import-PowerShellDataFile -LiteralPath $manifestPath).ModuleVersion

            $note = & $script:Builder -ModuleRoot $script:RepositoryRoot

            $note.Version | Should-Be $declared
            $note.Text.Length | Should-BeGreaterThan 200
        }
    }

    Context 'Error Handling' {
        It 'Fails when the changelog has no section for the version' {
            $root = New-ReleaseRoot -Version '1.3.0' -Changelog $script:Changelog

            { & $script:Builder -ModuleRoot $root } |
                Should-Throw -ExceptionMessage '*no ''## `[1.3.0`]'' section*'
        }

        It 'Does not take the section of a longer version for the one asked' {
            $changelog = @('## [1.2.0.1] - 2026-01-02', '', '- A patch.')
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $changelog

            { & $script:Builder -ModuleRoot $root } |
                Should-Throw -ExceptionMessage '*no ''## `[1.2.0`]'' section*'
        }

        It 'Fails when the section of the version is empty' {
            $changelog = @(
                '## [Unreleased]', '', '## [1.2.0] - 2026-01-01', '', '## [1.1.0] - 2025-12-01', '- Older.'
            )
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $changelog

            { & $script:Builder -ModuleRoot $root } |
                Should-Throw -ExceptionMessage '*section of CHANGELOG.md is empty*'
        }

        It 'Fails when the manifest has no ProjectUri to link the history to' {
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $script:Changelog -NoProjectUri

            { & $script:Builder -ModuleRoot $root } |
                Should-Throw -ExceptionMessage '*has no PrivateData.PSData.ProjectUri*'
        }

        It 'Fails, naming the key, when the manifest has no ModuleVersion' {
            $noVersion = "@{ PrivateData = @{ PSData = @{ ProjectUri = 'https://github.com/example/x' } } }"
            $extra = @{ 'IntuneScriptLab.psd1' = $noVersion }
            $root = New-ReleaseRoot -Version '1.2.0' -Changelog $script:Changelog -ExtraFile $extra

            { & $script:Builder -ModuleRoot $root } | Should-Throw -ExceptionMessage '*has no ModuleVersion*'
        }
    }
}
