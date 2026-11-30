#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.2.0' }

<#
    The README's list of the edits Repair-IntuneScript can make, held against the rules. The list
    had drifted once (#152): it left out the -ErrorAction Stop edit and counted its edits wrong.

    The rules are read as syntax trees. A rule offers an edit where it gives a finding a Fix: a
    hashtable key Fix, or an assignment to a member or an index named Fix. Every such rule must be
    named in the list, and the list must name no other. The literal text that a Fix's Replacement
    writes, such as ' -ErrorAction Stop' or 'exit 1', must be in the list too, so that a rule with a
    second edit cannot keep only the first. An edit built from the script's own text, or from a
    table elsewhere in the rule (the switch IslInteractiveCall appends, the replacement
    Get-IslReturnReplacement builds), has no literal to compare, and is held by its rule's name only.

    The two build gates of the README's "Upgrading from 0.34" section are run as written, each in a
    new process, against a folder with a script that cannot be analyzed: the gate for 0.34.0 passes
    on it and the one for 0.35.0 fails the step, as the section says. Those tests start processes,
    so they are tagged Integration.
#>

BeforeDiscovery {
    $repositoryRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $rulesFolder = Join-Path -Path (Join-Path -Path $repositoryRoot -ChildPath 'Private') -ChildPath 'Rules'
    $astTypes = 'System.Management.Automation.Language'

    $offering = [System.Collections.Generic.List[string]]::new()
    $texts = [System.Collections.Generic.List[hashtable]]::new()
    foreach ($file in Get-ChildItem -LiteralPath $rulesFolder -Filter 'Find-Isl*.ps1') {
        $rule = $file.BaseName -replace '^Find-', ''
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)

        # The value of each Fix: from @{ Fix = ... }, and from $x.Fix = ... or $x['Fix'] = ...
        $fixValues = @(
            foreach ($table in $ast.FindAll({ param($node) $node -is "$astTypes.HashtableAst" }, $true)) {
                foreach ($pair in $table.KeyValuePairs) {
                    $isFixKey = $pair.Item1 -is "$astTypes.StringConstantExpressionAst" -and
                    $pair.Item1.Value -eq 'Fix'
                    if ($isFixKey) {
                        $pair.Item2
                    }
                }
            }
            $assignments = $ast.FindAll({ param($node) $node -is "$astTypes.AssignmentStatementAst" }, $true)
            foreach ($assignment in $assignments) {
                $left = $assignment.Left
                $name = $null
                if ($left -is "$astTypes.MemberExpressionAst") {
                    $name = "$($left.Member)"
                } elseif ($left -is "$astTypes.IndexExpressionAst" -and
                    $left.Index -is "$astTypes.StringConstantExpressionAst") {
                    # Only a constant index names a key; $seen[$name] could be anything
                    $name = $left.Index.Value
                }
                if ($name -eq 'Fix') {
                    $assignment.Right
                }
            }
        )
        if ($fixValues.Count -eq 0) {
            continue
        }
        $offering.Add($rule)

        # The literal text of each Replacement, leaving out an empty one (a line removed) and a
        # regular expression ('(?i)PWD', which matches the old text)
        foreach ($fixValue in $fixValues) {
            foreach ($table in $fixValue.FindAll({ param($node) $node -is "$astTypes.HashtableAst" }, $true)) {
                foreach ($pair in $table.KeyValuePairs) {
                    if ($pair.Item1.Extent.Text -ne 'Replacement') {
                        continue
                    }
                    # Quoted text only: member and command names are string constants as well
                    $constants = $pair.Item2.FindAll({
                            param($node)
                            $node -is "$astTypes.StringConstantExpressionAst" -and
                            "$($node.StringConstantType)" -ne 'BareWord'
                        }, $true)
                    foreach ($constant in $constants) {
                        $text = $constant.Value.Trim()
                        if ($text -and -not $text.StartsWith('(?')) {
                            $texts.Add(@{ Rule = $rule; Text = $text })
                        }
                    }
                }
            }
        }
    }
    $script:OfferingRules = @($offering | ForEach-Object { @{ Rule = $_ } })
    $script:ReplacementTexts = @($texts)
    $script:AllOffering = @(@{ Offering = $offering.ToArray() })
}

BeforeAll {
    $repositoryRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $readmePath = Join-Path -Path $repositoryRoot -ChildPath 'README.md'
    $readme = [System.IO.File]::ReadAllText($readmePath).Replace("`r`n", "`n")
    $start = $readme.IndexOf('Some findings come with an edit the tool can make for you')
    $end = $readme.IndexOf('`Repair-IntuneScript` applies them', [Math]::Max($start, 0))
    $script:EditList = ''
    if ($start -ge 0 -and $end -gt $start) {
        $script:EditList = $readme.Substring($start, $end - $start)
    }
}

Describe 'The README''s list of the edits Repair-IntuneScript makes' -Tag 'Unit', 'Documentation' {

    It 'is in the README, between its opening sentence and the paragraph after it' {
        $script:EditList.Length | Should-BeGreaterThan 0
    }

    It 'lists <Rule>, which offers an edit' -ForEach $script:OfferingRules {
        $script:EditList.Contains("- ``$Rule``:") | Should-BeTrue -Because "$Rule gives a finding a Fix"
    }

    It 'names the edit ''<Text>'' of <Rule>' -ForEach $script:ReplacementTexts {
        $script:EditList.Contains($Text) | Should-BeTrue -Because "$Rule writes '$Text' as a Fix"
    }

    It 'names no rule that offers no edit' -ForEach $script:AllOffering {
        $named = @([regex]::Matches($script:EditList, '(?m)^- `(Isl\w+)`:') | ForEach-Object {
                $_.Groups[1].Value
            } | Sort-Object -Unique)

        $named.Count | Should-BeGreaterThan 0
        $Offering.Count | Should-BeGreaterThan 0
        @($named | Where-Object { $_ -notin $Offering }) | Should-BeCollection -Count 0
    }
}

Describe 'The README''s upgrade note: the two build gates it shows' -Tag 'Unit', 'Documentation', 'Integration' {
    BeforeAll {
        $script:ModuleRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
        # The module this tree holds, imported once for the run: a copy installed from the Gallery
        # would otherwise be tested in its place
        $loaded = Get-Module -Name IntuneScriptLab
        if (-not $loaded -or $loaded.ModuleBase -ne $script:ModuleRoot) {
            Import-Module (Join-Path -Path $script:ModuleRoot -ChildPath 'IntuneScriptLab.psd1') -Force
        }
        . (Join-Path -Path $script:ModuleRoot -ChildPath 'Tests\TestHelpers\TestHelpers.ps1')

        # The powershell blocks of the section, as written there: the gate for 0.34.0, then the one
        # for 0.35.0 and later
        $readmePath = Join-Path -Path $script:ModuleRoot -ChildPath 'README.md'
        $readme = [System.IO.File]::ReadAllText($readmePath).Replace("`r`n", "`n")
        $sectionStart = $readme.IndexOf("`n## Upgrading from 0.34`n")
        $sectionEnd = $readme.IndexOf("`n## ", [Math]::Max($sectionStart, 0) + 1)
        $script:UpgradeGates = @()
        if ($sectionStart -ge 0 -and $sectionEnd -gt $sectionStart) {
            $section = $readme.Substring($sectionStart, $sectionEnd - $sectionStart)
            $script:UpgradeGates = @(
                foreach ($match in [regex]::Matches($section, '(?s)```powershell\n(.*?)\n```')) {
                    , ([string[]]($match.Groups[1].Value -split "`n"))
                }
            )
        }

        function script:Invoke-UpgradeGate {
            <#
            .SYNOPSIS
                Runs one of the README's two upgrade gates against a folder of remediations.

            .DESCRIPTION
                Writes a Remediations folder with one detection script that has no finding and,
                with -Unanalyzable, a second one beside a settings file with a value that is not
                allowed, which Test-IntuneScript reports as an error for that script and does not
                analyze. Then runs the gate's statements from that folder with
                Invoke-CallerScript, as a script without a try runs them.

                Invoke-CallerScript starts the script with -File, so its statements run in the
                global scope, where the gate's preference reaches the module by itself. In a child
                scope, as when a script that sets no preference itself calls the gate with &, it
                does not, and only -ErrorAction Stop makes the gate stop.

            .PARAMETER Index
                0 for the gate written for 0.34.0, 1 for the one for 0.35.0 and later.

            .PARAMETER Scope
                Global runs the statements as the script itself; Child runs them in a script block
                called with &.

            .PARAMETER Unanalyzable
                Adds the script that cannot be analyzed.

            .EXAMPLE
                Invoke-UpgradeGate -Index 1 -Scope Child -Unanalyzable

                Runs the gate for 0.35.0 in a child scope against a folder with a script it cannot
                analyze.

            .INPUTS
                None.

            .OUTPUTS
                IntuneScriptLab.Test.CallerScriptResult. What the script did, from Invoke-CallerScript.
            #>
            [CmdletBinding()]
            [OutputType('IntuneScriptLab.Test.CallerScriptResult')]
            param(
                [Parameter(Mandatory)]
                [ValidateSet(0, 1)]
                [int]$Index,

                [Parameter(Mandatory)]
                [ValidateSet('Global', 'Child')]
                [string]$Scope,

                [Parameter()]
                [switch]$Unanalyzable
            )

            $name = 'upgrade-' + [guid]::NewGuid().ToString('N')
            $folder = Join-Path -Path $TestDrive -ChildPath $name
            $null = New-TestScript "$name\Remediations\A\Detect.ps1" (
                "if (Test-Path 'C:\x') { Write-Output 'ok'; exit 0 } else { Write-Output 'missing'; exit 1 }")
            if ($Unanalyzable) {
                $null = New-TestScript "$name\Remediations\B\Detect.ps1" 'exit 0'
                $settings = Join-Path -Path $folder -ChildPath 'Remediations\B\IntuneScriptLab.settings.psd1'
                Set-Content -LiteralPath $settings -Value "@{ MinimumSeverity = 'Fatal' }" -Encoding ascii
            }

            $gate = $script:UpgradeGates[$Index]
            if ($Scope -eq 'Child') {
                $gate = @('& {') + $gate + @('}')
            }
            $statements = @("Set-Location -LiteralPath '$folder'") + $gate
            Invoke-CallerScript -Statement $statements
        }
    }

    It 'shows two gates' {
        $script:UpgradeGates | Should-BeCollection -Count 2
    }

    It 'passes a folder whose scripts have no finding, written for <Version>' -ForEach @(
        @{ Index = 0; Version = '0.34.0' }
        @{ Index = 1; Version = '0.35.0' }
    ) {
        $run = Invoke-UpgradeGate -Index $Index -Scope Child

        $run.ReachedEnd | Should-BeTrue
        $run.ExitCode | Should-Be 0
    }

    It 'written for 0.34.0, passes on a script it could not analyze, as the note says' {
        $run = Invoke-UpgradeGate -Index 0 -Scope Child -Unanalyzable

        $run.ReachedEnd | Should-BeTrue
        $run.ExitCode | Should-Be 0
        $run.ErrorId | Should-BeCollection -Count 1
        $run.ErrorId[0] | Should-BeLikeString 'SettingsInvalid,*'
    }

    It 'written for 0.35.0, fails the step on a script it could not analyze, in the <Scope> scope' -ForEach @(
        @{ Scope = 'Global' }
        @{ Scope = 'Child' }
    ) {
        $run = Invoke-UpgradeGate -Index 1 -Scope $Scope -Unanalyzable

        $run.ReachedEnd | Should-BeFalse
        $run.ExitCode | Should-Be 1
    }
}
