# Changelog

All notable changes to this module are recorded here. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versioning follows
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Versions before 0.25.0 were released from a private repository where the module began; their
entries are carried over from the manifest's release notes.

## [Unreleased]

### Added

- An "Upgrading from 0.34" section in the README, for the change in how the commands fail. It
  shows a build gate written for 0.34.0 and the same gate for 0.35.0, with
  `$ErrorActionPreference = 'Stop'` and `-ErrorAction Stop`, and a table of what a calling script
  saw under each version. A gate script copied from 0.34.0's `Examples` sets the preference in its
  own scope only. Under 0.35.0, called with `&` from a script that does not set the preference in
  the global scope, it passes on a script it could not analyze. A GitHub Actions `pwsh` step sets
  the preference there, so the workflow of 0.34.0 still fails the step. The section says to copy
  both files again. A test runs both gates as written (#164).

### Changed

- The GitHub release notes are built by `Build/Build-ReleaseNote.ps1`, which the release workflow
  runs to create the release and `Build/Publish-Module.ps1` runs before it stages anything. The
  release rehearsal of every pull request therefore fails when the manifest's version has no
  `CHANGELOG.md` section, or an empty one, and so does a release, before the Gallery upload rather
  than after it. The notes link the history through the manifest's `ProjectUri` (#161).

### Fixed

- The release workflow published 0.35.0 to the Gallery and then failed to create its GitHub
  release: the job that builds the release notes took every `.psd1` file at the repository root
  for the module manifest, and `PSScriptAnalyzerSettings.psd1` has been there since the source
  was laid out as the standards ask (#73). It reads `IntuneScriptLab.psd1` by name, as the publish
  job does.

## [0.35.0] - 2026-11-29

The module follows ai-powershell-standards 2.0.0 (#77). Most of the work is inside it: every
nested helper is a private function of its own, the source is laid out as the standards ask, and
the module runs under strict mode. What a caller notices is how the commands fail. Every command
ends on a failure the way a compiled cmdlet does, where it used `throw`, and each failure the
module detects has an error ID of its own, listed in the README. **A script that calls a command
and must stop when it fails sets `$ErrorActionPreference = 'Stop'` or makes the call inside `try`,
and a build gate on `Test-IntuneScript` passes `-ErrorAction Stop`, or it passes on scripts that
were never analyzed.** The commands that take several scripts or logs report one that fails and
go on with the rest. `-WhatIf` and `-Confirm` preview the commands that run a script or write a
report, and a run as another account copies its script to a folder that only SYSTEM, the
Administrators, the caller and the run's own account can change. CI gains a credential scan, a
performance gate and a rehearsal of the release on every pull request.

### Added

- A credential scan in CI: the `credentials` job of the quality gates, which the release runs too,
  scans every commit of every branch and tag, and the files of the checkout, with gitleaks 8.30.1
  pinned by hash. It writes `REDACTED` in place of each value it finds (CIC-12, #127).
- A performance gate in CI: the tests job runs the performance tests three times and fails when
  the median time of a reader at 10,000 lines is more than twice its baseline for that runner
  image, or its memory a quarter more, recorded in `Tests/Performance/Baselines.psd1` (#136).
- Performance tests for `Get-IntuneAgentLog` and `Get-IntuneAgentTimeline` on a generated log of
  10,000 lines, run with `Tests/Invoke-Tests.ps1 -TestType Performance` and in CI, and security
  tests, tagged `Security` and run with `-Tag Security`, that a `-Credential` password reaches the
  Task Scheduler and no stream, error, result or file (#135).
- `-WhatIf` and `-Confirm` on the commands that start a script or write a report. The five
  `Invoke-Intune*Test` commands say which script or command line they would run, in which context
  and architecture, run nothing and return nothing. `Export-IntuneAgentDiagnostic` and
  `Export-IntuneFindingSarif` say which file they would write and write nothing.
  `Get-IntuneScriptHealth` still reads the tenant and returns its reports under `-WhatIf`, but
  creates no report export job, so the device columns of the apps stay empty, and does not write
  the file of `-MarkdownPath`.
- A Gallery downloads badge in the README that sums the per-version download counts, because the
  Gallery's own total is broken (PowerShell/PowerShellGallery#347 and #350: 0 for this module, stuck
  or wrong for others). `.github/workflows/gallery-downloads.yml` reads every version from the v2
  feed daily and publishes a shields.io endpoint file on the `badges` branch when the number moves;
  it is reusable from another module's repository through `workflow_call` with the package name.
- `Tests/Invoke-Tests.ps1`, the one script that runs the suites, on a developer's computer and in
  every CI job. It shuffles the order, puts the seed in its failure message and takes it back with
  `-ShuffleSeed`, and fails when Pester's result is not `Passed` or when no test passed or failed,
  as when a filter leaves every test out. The CI jobs checked the failed tests and the failed
  files only, so a failed `BeforeAll` passed, and the Windows PowerShell 5.1 and ARM64 jobs were
  not shuffled.
- A `rehearsal` job in `quality-gates.yml` that runs `Build/Publish-Module.ps1 -WhatIf` on every
  pull request, so that a release which would fail at the tag fails before the merge. The same
  workflow now also runs every night.
- A `.gitattributes` file that checks every text file out with LF on every platform, so that a
  Windows runner, a Linux runner and a developer test the same bytes. The three scripts the
  validation kit uploads or runs on the lab devices keep CRLF everywhere. `Build/Build-Help.ps1`
  writes the compiled help with LF wherever it runs, so a build on Windows gives the committed
  file byte for byte. A release is staged from a checkout on a Windows runner, so the scripts of
  a package published from now on have LF line endings where that checkout gave them CRLF, and
  their file hashes differ from those of an earlier version for that reason alone.

### Changed

- A test that starts a process, reads the real machine or runs a script as a caller would is
  tagged `Integration`, and `Tests/Invoke-Tests.ps1 -TestType Unit` leaves it out: the unit run
  takes 69 seconds instead of 157 on a Windows 11 laptop. `-TestType Integration` runs those tests
  with the integration suites, and the build and the ARM job run them in a run of their own (#70).
- The test suites run under strict mode, as the module does: `Tests/Invoke-Tests.ps1` no longer
  turns it off around the Pester run (ERR-03, #70).
- `SECURITY.md` classifies the data the module handles and lists the threats to it by STRIDE
  category, each with the control the module has (#132).
- The rule order, the table of in-box modules, the Windows release builds and the events of the
  agent logs are data files under `Data`, read when the module is imported, and ship in the
  package. A data file that is missing or does not parse fails the import, as a function file
  does (#134).
- `Build/Invoke-Build.ps1` is the one local build: it rebuilds the help and `docs/Rules.md`,
  checks the Markdown links, runs PSScriptAnalyzer through `Build/Invoke-Analysis.ps1`, which the
  tests job now runs too, and runs the unit suites in PowerShell 7 and Windows PowerShell 5.1
  (#138).
- CI checks the anchors and relative links of the README and the other Markdown with
  `Build/Test-MarkdownLink.ps1`, in the `help` job on Linux, where a link that differs from its
  file in case fails as it does on GitHub (#137).
- `Export-IntuneAgentDiagnostic` lists the modules loaded in the session, with their versions and
  folders, in `Device\system.txt`; a folder under the user's Documents, which folder redirection
  can put on a share named after the user, is written from `<Documents>`, and one under the
  profile from `%USERPROFILE%` (#133).
- `Test-IntuneDeployedScript` checks the folder it writes each deployed script to: the policy is
  refused with `PolicyIdInvalid` when its id holds anything but letters, digits, `-` and `_`, as
  a Graph id does, and with `PolicyPathOutsideWorkFolder` when the resolved path would leave the
  work folder. The characters of the display name are still replaced to keep the folder name
  readable (#131).
- `-Name`, `-Id`, `-IncludeRule` and `-ExcludeRule` refuse a value of more than 1,000 characters
  with `InputTooLong` before the command does anything (SEC-16); `$null` and an empty value still
  mean "not given". `Test-IntuneAssignmentFilter -Rule` refuses one of more than 3,072 characters
  when it binds, the most the service takes: a rule of 3,073 characters is refused by Graph's
  `validateFilter` (#130).
- Every private function has full comment-based help, the only documentation these functions
  have: a synopsis of one line and at most 80 characters, a description, an entry for each
  parameter, an example, and `.INPUTS` and `.OUTPUTS`. Each declares its output type, and
  `.OUTPUTS` names it; `Get-IslExportReport` declares `[object]` where it declared
  `[PSCustomObject]` (#66). `Tests/Unit/Module.PrivateHelp.Tests.ps1` holds every private
  function to that. The synopses of seven analyzer rules are shorter, and `docs/Rules.md` with
  them.
- The functions of the PSScriptAnalyzer rule module, `IntuneScriptLab.Rules.psm1`, have the same
  help, and the private help test covers them. Each `Measure-Isl*` rule says which findings it
  reports and declares the `DiagnosticRecord[]` it returns. Private parameters that had no type
  have one, and two `[bool]` parameters are switches: `Resolve-IslRulePath -Check32BitOn64System`
  and `Compare-IslRequirementOutput -TimedOut`. `Get-IslDsregStatus`, `Get-IslInboxModule` and
  `Select-IslRuleCandidate` write their strings and candidates one at a time, as their output
  types say, where they returned an array (#66).
- `-Path` of `Invoke-IntuneDetectionTest`, `Invoke-IntunePlatformScriptTest` and
  `Invoke-IntuneRequirementTest`, and `-Rule` of `Test-IntuneAssignmentFilter`, take an array:
  several scripts or rules passed directly give one result each, as they do from the pipeline,
  where a list passed directly failed to bind. A single value still binds as before. `-Rule`
  refuses a rule that is only whitespace as well as an empty one. `-Settings`, `-Actual` and
  `-Device` are typed `[object]`, which they took already. The synopses of 16 commands are at
  most 80 characters, and a contract test holds every command's synopsis to that and to the one
  in its source (#67).
- No function of the module assigns to its own parameter any more. The default log folder, the
  `.zip` added to a package path, the default architecture and the resolved script context are
  kept in locals, and `Tests/Unit/Module.ParameterReuse.Tests.ps1` holds every function to it.
  `Test-IntuneScript` and `Get-IntuneScriptHealth` write their findings and reports one at a
  time, as their output types say. `Export-IntuneAgentDiagnostic` passes `-NoTypeInformation`
  to `Export-Csv` on Windows PowerShell 5.1 only: PowerShell 7.7 warns on every call that the
  switch is obsolete, and 7 writes no type line without it. The seven `Assert-*` functions keep
  their end block, which `New-ShouldAssertion` needs to read the whole pipeline, and say so in
  a `# Exception to FUN-21` comment (#67).
- The command of every help example is in a fenced `powershell` block in the help Markdown,
  and the help pages use words where they used arrows. `Build/Build-Help.ps1 -ValidateOnly`,
  which the `help` job runs, fails when an exported command has no help page, a page has no
  command, or a command's documented parameters differ from its real ones, `-WhatIf` and
  `-Confirm` included; each failure says how to put it right (#68). `Get-Help` no longer prints
  a U+0080 character after the code of each example: PlatyPS 1.0.3 writes a paragraph that holds
  only that character, and the help build drops it.
- `Examples/Invoke-IntuneScriptGate.ps1` writes its summary and its GitHub workflow commands as
  information records shown on the console, which the host writes to standard output as it did
  `Write-Host`'s lines, and resolves each `-Path` as a literal path: a folder name with
  square brackets is found, and a wildcard such as `./Intune/*` is no longer expanded, so name
  the folder instead. The download of an Intune report export refuses a redirect. Registry
  reads take literal paths, a version check compares the whole version, and the help of two
  functions describes the corrupted text in ASCII, as `docs/Rules.md` does with it (#69).
- The test files import the module once for a run, and only when the copy that is loaded is not
  the one of the tree under test, and no longer remove it afterwards. The contract test still
  imports it anew. The unit suites took 243 s and take about 115 s on the same computer; the
  scan of the WhatIf test for unpinned calls looks each command up once and fell from 27 s to
  7 s. The shared test helpers are advanced functions with full help and named output types (#70).
- The README has a table of contents, a quick start with the output of a real run, requirements
  as a minimum and a recommended value with the modules that each layer needs, a command that
  checks each way of installing, and a table of the error IDs the commands raise with what to do
  about each. The three badges that showed typed-in text are gone. The workflow example and
  `Examples/intune-script-gate.yml` set `$ErrorActionPreference = 'Stop'` before they call the
  gate script (#72).
- The source is laid out as the PowerShell standards ask, and CI checks it with
  `PSScriptAnalyzerSettings.psd1`: `else`, `catch` and `finally` follow the closing brace,
  hashtables are not padded to line up, and functions have two blank lines around them. The
  shipped `Examples/` change in layout only (#73).
- The helper functions nested in `Test-IntuneScript`, `Test-IntuneWin32Requirement`,
  `Invoke-IntuneWin32AppTest`, `Test-IntuneAssignmentFilter`, `Export-IntuneFindingSarif`,
  `Export-IntuneAgentDiagnostic`, `Get-IntuneScriptHealth`, `Test-IntuneDeployedScript`,
  `Compare-IntuneDeployedScript`, `Get-IslSetting`, `Get-IslAgentLogEvent`,
  `Invoke-IslGraphRequest`, the assignment filter parser `ConvertFrom-IslFilterRule` and three
  analyzer rules (`IslInteractiveCall`, `IslExitCodeIssue`, `IslModuleDependency`) are private
  functions of their own, each an advanced function with help and tests (#65), and the three
  files that held several functions, `Assert-IntuneResult.ps1`, `Find-IslAstNode.ps1` and
  `Resolve-IslAccount.ps1`, are split into one file for each function.
  `Test-IntuneDeployedScript`, `Compare-IntuneDeployedScript` and `Get-IntuneScriptHealth` select
  the tenant's policies through one function where each had its own copy, and
  `Test-IntuneDeployedScript` selects rules through the one `Test-IntuneScript` uses. A settings
  value that is not allowed still ends `Test-IntuneScript` with
  `SettingsInvalid,Test-IntuneScript`. One error changes: a detection rule entry that is `$null`,
  for the app or for one of its `-DependsOn` or `-Supersedes` apps, ends
  `Invoke-IntuneWin32AppTest` with `DetectionRuleEmpty` among its argument checks, before
  `-WhatIf` is answered and anything runs, where it ended with the parameter-binding error of
  `Test-IntuneWin32Rule` once the flow had started.
- The README's section headings no longer carry the version that introduced each feature, the
  tenant pre-flight paragraph no longer says since when each check exists, and the roadmap points
  at this changelog instead of listing versions; a first-time reader wants the overview, and the
  history is here. The changelog's own preamble no longer links to the private repository the
  module came from.
- The `help` job in `quality-gates.yml`, the one that runs on Linux, also analyzes a folder of two
  fixture scripts with `Test-IntuneScript` and fails unless the return-before-exit detection and the
  silent Win32 detection are reported with the script type taken from the folder names. The static
  analysis needs only the file, and that is now tested where it is claimed.
- `Validation/Findings.md` records an enrollment of the Windows 11 Home ARM64 device: in 75 minutes
  and 11 syncs the service never sent the Intune Management Extension, so the agent's behaviour on
  ARM64 stays a host survey until a Pro or Enterprise ARM64 device is available. The LAPS
  settings-catalog policy failed on every node with `0x86000011` on Home, as the CSP's edition list
  says.
- `Build/Publish-Module.ps1` requires PowerShell 7.6, since 7.4 left support on 10 November 2026. It
  reads the Gallery API key from one vault, the default one or the one the new `-VaultName`
  parameter names, where it searched every registered vault, and it keeps the key a `SecureString`
  until the publish call. The staged module's exported commands are compared with the manifest's
  `FunctionsToExport` by name, where only the counts were compared.
- The release script and the contract test count a line break in the manifest's `ReleaseNotes` and
  `Description` as two characters, the larger of the two counts the Gallery could apply.
- `Build/Build-Help.ps1` and `Build/Build-RuleReference.ps1` run under strict mode, and the help
  build refuses any placeholder in double braces, where it looked for `{{ Fill` only.
- The manifest no longer sets `CompanyName` to an empty string. The package's metadata is the same
  without the key.
- CI installs Pester 6.2.0 and PSScriptAnalyzer 1.25.0 exactly, where it took any Pester 6 from
  6.2.0 on and the newest PSScriptAnalyzer.
- `Get-IntuneAgentLog`, `Get-IntuneAgentTimeline` and `Export-IntuneAgentDiagnostic` end on a
  failure with a terminating error raised the way a compiled cmdlet raises one, where they used
  `throw`. Each failure has an ID of its own in `FullyQualifiedErrorId`: `UnknownAgentLogEvent`,
  `CmTraceTimestampInvalid`, `DiagnosticPackageExists`. **A script that calls one of them without
  `try` and without `$ErrorActionPreference = 'Stop'` now goes on at its next statement after the
  failure, where it used to end.** In return, `-ErrorAction SilentlyContinue` on the call no longer
  lets the command carry on past its own failure.
- `Get-IntuneAgentLog` reports a path that does not exist, and a log it cannot read or parse, as
  an error for that one item and goes on with the others, where the first such item ended the
  command. The same holds for `Get-IntuneAgentTimeline` and `Export-IntuneAgentDiagnostic`, which
  read the logs through it: the timelines are built from the logs that could be read, and the
  package is still written, with every log in it. `-ErrorAction Stop` ends the command at the
  first such error.
- The five `Invoke-Intune*Test` commands end on a failure with a terminating error raised the
  way a compiled cmdlet raises one, where they used `throw`. The messages are the same, and each
  failure the harness detects has an ID of its own in `FullyQualifiedErrorId`:
  `CredentialWithSystemContext`, `HostArchitectureUnavailable`, `HostNotFound`,
  `ProcessStartFailed`, `ScheduledTaskNotRegistered`, `ScheduledTaskNotStarted` and
  `FolderAccessNotGranted`, and for the arguments of `Invoke-IntuneWin32AppTest` `DetectionMissing`,
  `DetectionRuleEmpty`, `IntentCommandMissing`, `RelatedAppNameMissing` and
  `RelatedAppDetectionMissing`. **A script
  that calls one of them without `try` and without `$ErrorActionPreference = 'Stop'` now goes on
  at its next statement after the failure, where it used to end.** In return,
  `-ErrorAction SilentlyContinue` on the call no longer lets the command carry on past its own
  failure.
- `Invoke-IntuneDetectionTest`, `Invoke-IntuneRequirementTest` and `Invoke-IntunePlatformScriptTest`
  report a script that cannot be run, such as one that is not there or one asked to run in a host
  the device does not have, as an error for that script, and go on with the next one from the
  pipeline, where the first such script ended the command. `-ErrorAction Stop` ends the command at
  that error. `Invoke-IntuneRemediationTest` and `Invoke-IntuneWin32AppTest` run one flow, and a
  step of it that cannot be run ends the command: no result is returned, and the steps that would
  have followed do not run.
- `Test-IntuneDeployedScript`, `Compare-IntuneDeployedScript`, `Get-IntuneScriptHealth` and
  `Test-IntuneAssignmentFilter` end on a failure with a terminating error raised the way a compiled
  cmdlet raises one, where they used `throw`. A request that Microsoft Graph refused ends the
  command with Graph's own error, unchanged, and the failures the module detects have IDs of their
  own: `GraphModuleNotLoaded`, `LocalPathNotFolder`, `DeviceFactsNeedWindows`, and for the app
  install export `ExportJobTimedOut`, `ExportJobFailed` and `ExportHasNoCsv`. **A script that calls
  one of them without `try` and without `$ErrorActionPreference = 'Stop'` now goes on at its next
  statement after the failure, where it used to end.** What these commands return for a tenant
  they can read is unchanged. `Get-IntuneScriptHealth` still returns its reports when only the
  file of `-MarkdownPath` could not be written, and reports that as an error which
  `-ErrorAction Stop` turns into the end of the command.
- `Test-IntuneScript` and `Repair-IntuneScript` report a path that is not there, and a script
  that cannot be analyzed or written, as an error for that one item and go on with the other
  scripts, where the first such item ended the command. `-ErrorAction Stop` ends the command
  there. **A script of your own that gates a build on `Test-IntuneScript` has to pass
  `-ErrorAction Stop`, or it passes on scripts that were never analyzed**, unless it runs in the
  global scope with `$ErrorActionPreference = 'Stop'`, as one started with `pwsh -File` does.
  `Examples/Invoke-IntuneScriptGate.ps1`, the PSScriptAnalyzer rule module and
  `Should-PassIntuneAnalysis` pass it: the gate and the assertion fail on such a script, and the
  help's example of a build gate shows it. A `-Settings` argument that is wrong still ends
  `Test-IntuneScript` before any script is analyzed. A path that is not there leaves one record in
  a caller's `-ErrorVariable`, here and in `Get-IntuneAgentLog`, where it left three or four.
- `Test-IntuneWin32Rule`, `Test-IntuneWin32Requirement`, `Get-IntuneAnalyzerRulePath` and the
  `Should-` assertions end on a failure with a terminating error raised the way a compiled cmdlet
  raises one, where they used `throw`, with the IDs `RuleOperatorMissing`, `RuleValueMissing`,
  `RuleValueNameMissing`, `RegistryHiveUnknown`, `RuleIsScript`, `RuleTypeUnknown`,
  `WindowsReleaseUnknown`, `AnalyzerRulesMissing` and `PesterAssertionNotSupported`. A settings
  file with a value that is not allowed is `SettingsInvalid`. With this, no command of the module
  ends with `throw` any more.
- The module's functions run under strict mode, set once in the root module. A read of a variable
  that was never assigned, or of a member that is not there, is an error where it was a silent
  `$null`. Graph replies, export rows and the other data with optional members are read through one
  private accessor that takes a dictionary and an object alike, so a reply that leaves out an
  optional field, such as a policy without a run schedule or a remediation script, is read as
  before.
- Importing the module fails when its `Private`, `Private\Rules` or `Public` folder is missing or
  when one of their files fails to load. A file that did not parse wrote an error and left the
  module imported without the commands of that file.

### Removed

- The 4,000-character limit on the package's tags, from the release script and the contract test.
  The PowerShell Gallery has no such limit on the list it shows, which carries two tags for every
  exported command, so the check could only ever refuse a release the Gallery would accept.

### Fixed

- The README's list of the edits `Repair-IntuneScript` makes left out `-ErrorAction Stop` on a
  probing cmdlet in a remediation and counted its edits wrong. It is now a list by rule, which a
  test holds to the rules that offer an edit (#152).
- A run as another account (`-Credential`) copied its script to a folder under
  `ProgramData\IntuneScriptLab\Runs` that inherited ProgramData's grant to every local user to add
  files, so another user of the machine could change the script that then ran as the account, or
  the output the harness read back. Each run now copies to a folder of its own,
  `ProgramData\IntuneScriptLabRun-<id>`, created with an access list for SYSTEM, the Administrators
  group and the caller only; the run's account is granted Modify on what is in it once the copy
  is there, and no Delete on the folder itself. Something already there under the name refuses
  the run with `RunFolderUnsafe`.
- `Repair-IntuneScript` replaced the non-ASCII characters of a script saved in an ANSI code page
  with U+FFFD, and wrote that back, on a host whose system code page is UTF-8 ("Use Unicode UTF-8
  for worldwide language support"): there, the fallback for a file without a byte order mark is a
  UTF-8 decode too. A file whose bytes do not decode without loss is now left as it is, with a
  warning that says how to convert it by hand (#75).
- `Compare-IntuneDeployedScript` ended with `The property 'Count' cannot be found on this object`
  when a script and its local copy differed and one of them had a single line once the blank lines
  at its end were left out: the line came back as a string, which has no `Count` under strict
  mode. It reports the script as `Drifted`, with the first line that differs.
- `Get-IntuneScriptHealth -Id` with no `-Name` analyzed and compared every policy of the tenant,
  then kept only the requested ones: it passed its default `-Name` of `*` on to
  `Test-IntuneDeployedScript` and `Compare-IntuneDeployedScript`, which select by name as well as
  by id when a name is given. It passes `-Name` on only when the caller gave one, so `-Id` alone
  reads only those policies, and a policy that cannot be read elsewhere in the tenant no longer
  ends the command.
- `Test-IntuneScript` ended with `The property 'Value' cannot be found on this object` on a
  script that calls a method whose name is a variable, such as `$host.UI.$m()` or
  `[pscredential]::$m($user, $secure)`. The interactive-call rule (`IslInteractiveCall`) now
  leaves such a call alone, since which method it calls cannot be known from the script, and a
  credential built that way counts as one that may be a name (#109).
- A version in an assignment filter with a part too large for a 64-bit number, such as
  `10.0.99999999999999999999`, is not a version that `Test-IntuneAssignmentFilter` can order, so
  `-gt`, `-ge`, `-lt` and `-le` on it do not match, `-eq` does not match even the same text, and
  `-ne` does, as for any other text that is not a version. It ended the command with a conversion
  error (#106). No experiment shows what Intune does with such a version.
- A `Severity` setting that is not a hashtable, such as `Severity = 'Error'` in a settings file
  or in `-Settings`, ends `Test-IntuneScript` with `SettingsInvalid` and a message that names the
  source. It ended with a strict-mode error, `PropertyNotFoundStrict`, that named neither the
  source nor the setting (#105). A value such as `0`, `$false`, `''` or `@()`, which was ignored,
  is refused the same way; an empty hashtable gives no overrides.
- `Export-IntuneAgentDiagnostic` left every registry value whose name starts with `PS`, such as
  `PSVersion`, out of the registry text. Only the five properties that the PowerShell provider
  adds to each key are left out now.
- One log that `Export-IntuneAgentDiagnostic` could not copy ended the whole export with no
  package. A log is now opened with delete sharing as well, so a writer that holds it with delete
  access does not keep it out, and the agent can rename or rotate it during the copy. A log that
  still cannot be copied, such as one that rotated away after the folder was listed, is reported
  as a non-terminating error and named on a "Logs not copied" line of the manifest, and the rest
  of the package is written; `-ErrorAction Stop` ends the export there. A failure while the zip
  is written no longer leaves an incomplete zip at the destination, which under `-Force` had
  already replaced the earlier package.
- `Get-IntuneAgentLog -EventName` would have skipped lines of an event whose pattern has
  alternatives at its top level, such as `Script failed|Script timed out`: the text the pattern
  starts with, which the reader looks for before it runs the pattern, was taken from the first
  alternative only. Such a pattern now has no such text and every line is tried. A numbered
  backreference in an event pattern, such as `\1`, referred to a group of another pattern once
  the reader joined the patterns into one, and it now refers to the pattern's own group. No event
  pattern of the module has either; the reader is ready for one that does.
- A Graph request that failed with 429, 503 or 504 and whose response had no `RetryAfter` member,
  such as the `HttpWebResponse` of a `WebException`, wrote the strict-mode error "The property
  'RetryAfter' cannot be found" before it tried again, and under `-ErrorAction Stop` ended with
  that error in place of Graph's own, which hid the status code from the caller. It now waits the
  doubling delay and tries again without an error.
- A test of `New-IslFinding` left out a mandatory parameter and expected an error. A host that can
  prompt asks for the value instead, so the suites waited for an answer at a console and wherever
  the standard input stayed open. The test reads the parameters from the command now, and a new
  test, `Tests/Unit/Module.Prompt.Tests.ps1`, fails for any call in a test file that leaves out a
  mandatory parameter of a function of the module.
- A test of the confirm preference inside a run starts the 32-bit host, which is emulated on the
  ARM64 runner, and the run there sometimes took longer than the test's timeout of 60 seconds.
  The run has 300 seconds now, the default of the commands.
- A test of `Get-IslAgentLogEvent` read the event table before anything had built it, so it failed
  whenever the shuffled order of the CI run put it first in its file. It builds the table first.
- Under PowerShell 7, a run whose script could not be copied to its run folder went on: the host
  was started on a file that was not there, and its complaint came back as the result of the
  script, with exit code -196608. The run now ends with the error of the copy, as it did under
  Windows PowerShell 5.1, and so does an install or uninstall of `Invoke-IntuneWin32AppTest` whose
  content folder cannot be copied. The run folder is removed in either case.
- A run that timed out and whose cleanup could not be run, because `taskkill.exe` could not be
  started, returned a `TimedOut` result without output and left the process running. It now ends
  with the error of the cleanup.
- With `$WhatIfPreference` set in the caller's session, the runtime harness did neither a preview
  nor a run: it skipped copying the script, started the host on the file that was not there, and
  returned the host's complaint as the result of the script, with exit code -196608. A run through
  a scheduled task, as SYSTEM or as another account, left its `IntuneScriptLab-*` task registered.
  The harness now previews, as it does for `-WhatIf`, and the commands that only read, such as
  `Test-IntuneDeployedScript`, work the same with the preference as without it.
- On Windows PowerShell 5.1, a run that timed out could end with an error instead of a result
  whose run state is `TimedOut`, when the caller's `$ErrorActionPreference` was `Stop`, as it is
  in a CI step. The cleanup ends the processes of the run with `taskkill.exe`, which reports a
  process that is already gone on its error stream, and 5.1 made a terminating error of that
  line. The process tree is now ended without that stream reaching PowerShell as errors, and a
  warning is written when a process could not be ended.
- Four tests were skipped on every run: the three of the SYSTEM-context integration suite, which
  are the only ones that launch a script through a scheduled task as SYSTEM, and the file-version
  test of `Test-IntuneWin32Rule`. Their skip condition read a variable that was set only after
  Pester had evaluated the condition. It is decided during discovery now, so the SYSTEM-context
  suite runs in an elevated session and is skipped in any other.

## [0.34.0] - 2026-10-15

A correction to the evidence behind one finding, found while writing up the validation lab. Round 9
concluded that a remediation included and excluded for the same group never runs; the device has
run it every hour since, because the service drops the exclusion and keeps the include. The
command's verdict on such a policy, silence, was already right, so no verdict changes; the evidence
string and Findings say what the device did. The validation kit's agent restart now works, and its
lab scripts and docs describe the kit as it is.

### Changed

- Validation kit: `Invoke-ValidationRound.ps1 -Action Trigger` stops the agent's process and starts
  the service, and prints the process start time before and after, since `Restart-Service` reported
  the service running and restarted nothing (round 11). `New-IntuneLabVm.ps1` makes its guest calls
  through `GuestAgent.ps1` instead of its own synchronous `qm guest exec`, whose results Windows'
  process id reuse mixed up. `Invoke-LabGuestScript.ps1`'s help describes the file-write transfer
  and the rerun after a lost result, and it and the two probe scripts require PowerShell 7.6 like
  the driver. The kit's README no longer points at the monorepo paths the module came from, and the
  experiment catalog's header says what it holds.

### Fixed

- `Test-IntuneDeployedScript` cited ASSIGN-INEX, round 9's remediation included and excluded for
  the same group, as evidence that a policy without an include never runs. That policy has an
  include: the service drops the exclusion, and the device has run it every hour since 28 September
  (186 probe records by 15 October, Graph run state updated 13 October, the policy unchanged since
  its creation). The evidence names ASSIGN-NONE and ASSIGN-EXCLONLY only, and
  `Validation/Findings.md` records the corrected result; the command's verdict on such a policy,
  silence, was already right. Its file `doesNotExist` finding cited `W32-FILE-NOTEXIST-PRESENT`;
  the experiment is `W32-FILE-NOTEXIST-FALSE`.
- `Tests/Unit/Private/Get-IslInboxModule.Tests.ps1` failed on a hosted runner that lacked
  `ConfigDefender` and `ConfigDefenderPerformance`, which the Defender platform update puts under
  System32 rather than the Windows image; the test allows the two to be absent from the host.

## [0.33.0] - 2026-10-15

Fixes to the CI pieces, found by running the gate script, the workflow template, the suite template
and the SARIF export against a repository laid out the way the templates describe. The gate leaves
out the two kinds of file the suite template puts under the script folders, the Pester suite and a
Win32 app's package content, so neither fails a build for findings that do not apply to it; the
SARIF export describes the policy rules and no longer throws on a policy check; the templates work
on Windows on ARM and use current action versions. No verdict changes.

### Fixed

- `Examples/Invoke-IntuneScriptGate.ps1` analyzed a Pester suite placed next to the scripts, where
  `Examples/IntuneScripts.Tests.ps1.template` puts it, and reported its `Import-Module
  IntuneScriptLab` as an `IslModuleDependency` warning, which failed a build at `-FailOn Warning`.
  Folders are searched by the gate now and `*.Tests.ps1` files are left out; a suite named directly
  on `-Path` is still analyzed.
- The gate also analyzed the contents of a Win32 app's `Package` folder (`Win32\<app>\Package\`,
  what becomes the `.intunewin`), and an `install.ps1` there, which the agent runs through the
  install command as SYSTEM, was read as a user-context platform script: every machine-wide write
  became an `IslContextIssue` warning, and the build failed at `-FailOn Warning`. Files under a
  `Package` folder are left out of a folder search; a `Packages` folder, which holds Win32 apps,
  stays in, and a file named directly on `-Path` is still analyzed.
- The gate's GitHub annotations percent-encode the `file=` and `title=` values as well as the
  message, so a script outside `-Root`, whose path stays absolute, no longer ends the property list
  at its drive letter.
- `Export-IntuneFindingSarif` described every `IslAssignmentIssue` as a Win32 app assignment at
  warning level, where the rule also reports a policy with no assignment and, as Information, a
  user-context script assigned to devices; `IslFilterIssue` and `IslScheduleIssue` had no entry and
  fell back to their bare names. All three carry a description, and a rule that reports at several
  severities takes the level of its most severe finding in the log. A policy check, which has no
  script behind it, made the export throw ("Invalid URI: The URI is empty"); it is written as a
  result without a location, with the policy's kind and name in front of the message.
- `Examples/intune-script-gate.yml` uses `actions/checkout@v7` and
  `github/codeql-action/upload-sarif@v4`; CodeQL Action v3 is deprecated from December 2026.
- `Examples/IntuneScripts.Tests.ps1.template` named its static tests after the file alone, so every
  remediation's detection was a test called `Detect.ps1`; the folder is part of the name now
  (`Report-Uptime/Detect.ps1`). Its 64-bit host test asked for `x64` outright, which Windows on ARM
  refuses; it runs the device's own 64-bit host, as the commands do by default since 0.30.0.

## [0.32.0] - 2026-10-13

Three small fixes found while running the agent-log and tenant posts against the lab: a timeline read
from a rolled log file now knows its kind, the README's log blocks show what the commands print, and the
health and drift tables fit a long policy name on one line. No verdict changes.

### Fixed

- `Get-IntuneAgentTimeline` reported `Kind` as `Unknown` for a policy or app whose lines all sat in
  a rolled log file: the rolled name (`HealthScripts-20260925-101500`) lost only its time part, so it
  never matched the log table. Both parts come off now, and such a timeline reads as Remediation or
  Win32App like one from the current file.
- The README's Enrollment Status Page block showed the `Log` column before it abbreviated
  `IntuneManagementExtension` to `Agent`, and its diagnostic block showed the result as a table
  where it has printed as a list with the size in MB since 0.28.0. Both now show what the commands
  print.
- The `Policy` column of the health report and drift tables was 26 characters wide, so a policy name
  such as `ISL-POST-FEEDBACK-RECURRED-SILENT` wrapped onto a second line and pushed the row apart.
  Both columns are 40 wide now.

## [0.31.0] - 2026-10-09

Four assignment filter messages, found while writing up `Test-IntuneAssignmentFilter` against the probe
results: a whitespace-only `-contains` value is warned about, a double quote inside a value is named as
the unescapable thing it is, exclude-mode warnings say what they mean for the assignment, and the
tenant-wide help example keeps to Windows filters. No verdict changes.

### Added

- The filter parser warns about a `-contains` value that is only whitespace: the service accepts
  `" "`, trims it to nothing, and every value contains that, so the clause matches every device
  (`FLT-W27`, `FLT-Y03`). `Test-IntuneDeployedScript` reports it as `IslFilterIssue` Information.
- In exclude mode, `Test-IntuneAssignmentFilter` and `Test-IntuneDeployedScript` say what a
  warning means for the assignment: a clause that never matches excludes nobody, so the assignment
  reaches every device in the group; one that matches every device excludes everybody. Include
  mode keeps the parser's text.

### Changed

- A double quote inside a filter value (`"say \"hi\""` or `"say ""hi"""`) is now refused with a
  message saying that no escape exists and that `-contains` or `-startsWith` on the parts around
  the quote is the way through (`FLT-V44`, `FLT-V45`), instead of "expected 'and', 'or' or ')'".
- The `Test-IntuneAssignmentFilter` help example that checks every filter in a tenant keeps to the
  Windows platform first, since the parser's property set and value tables are the Windows ones.

## [0.30.0] - 2026-10-08

Three Win32 harness changes, found by running a blog post's demo on a developer machine and on the lab
device: the launcher no longer passes a per-user `cmd.exe` setting on to the install command, the 32-bit
host warning reads the batch file an install command names, and `-Architecture` follows the device's own
64-bit host, so the Win32 commands run unchanged on Windows on ARM.

### Changed

- `Invoke-IntuneDetectionTest`, `Invoke-IntuneRequirementTest` and `Invoke-IntuneWin32AppTest` no
  longer default `-Architecture` to `x64`, which Windows on ARM refuses because there is no x64
  host there. Left out, the architecture is the device's 64-bit host: `x64` on an x64 device,
  `arm64` on Windows on ARM, the host the agent uses for Win32 detection and requirement scripts
  with "run as 32-bit" off. `-Architecture x64` and `arm64` still name one host each and are
  still refused on the other CPU; the result's `Architecture` says which host ran.

### Fixed

- A Win32 install or uninstall command named as a bare batch file (`install.cmd`) failed with
  "'install.cmd' is not recognized" from `Invoke-IntuneWin32AppTest` on a machine where
  `NoDefaultCurrentDirectoryInExePath` is set in the caller's environment, a per-user shell
  setting that stops `cmd.exe` looking in its working folder. The agent's `cmd.exe` runs without
  the caller's profile, so the harness now starts its child processes without the variable.
- `Invoke-IntuneWin32AppTest` warned about the 32-bit host only when `powershell` appeared on the
  install or uninstall command line. A `powershell.exe` call inside the batch file the command
  line names (`install.cmd`) runs 32-bit just the same, from the agent's 32-bit `cmd.exe`, and now
  gets the same warning, naming the file and line.

## [0.29.0] - 2026-10-07

One finding from a real device, found by running a blog post's example through Intune: a remediation that
writes to stderr is a script error whatever its exit code, and the harness had said Recurred since round 1.
The harness, a rule, the evidence and the help follow the device now.

### Added

- `IslOutputIssue` warns about `Write-Error` and an unguarded cmdlet in a remediation script, the way it did
  for Win32 detection scripts, since either makes the agent report a script error instead of running the
  post-detection; the unguarded cmdlet carries `-ErrorAction Stop` as its fix.

### Fixed

- **`Invoke-IntuneRemediationTest` reported Recurred for a remediation that writes to stderr and exits 0.** On
  the device that run is a script error: `RemediationStatus` 3, Graph `remediationState` `scriptError`, the
  error text attached, no post-detection. The harness now reports Failed, skips the post-detection and warns
  that the exit code was 0. A detection that writes to stderr and exits 0 is still Without issues, as before.
  Measured in user context on the lab device with five one-off remediations (round 11, `REM-STDERR-*`).

## [0.28.0] - 2026-10-06

Two commands run several times faster, the fixer applies eight more edits, the Graph calls are retried
and judge a device group by its whole membership, three harness commands take the pipeline, and two
tables the rules report from are held against real hosts by tests. The first items are the slow ones
found by measuring; the lab device was started once, to re-capture the in-box module list.

### Added

- `Invoke-IntuneDetectionTest`, `Invoke-IntunePlatformScriptTest` and `Invoke-IntuneRequirementTest` take script
  paths from the pipeline, by value or from a `FullName` or `PSPath` property, so `Get-ChildItem .\Detections |
  Invoke-IntuneDetectionTest` runs each one. `Test-IntuneWin32Rule`, `Test-IntuneWin32Requirement` and
  `Export-IntuneAgentDiagnostic` results have a format view, like every other result type; the module contract
  test now requires one for every output type an exported command declares.

- `Repair-IntuneScript` applies eight more edits, each the one the finding's message asks for: `-Force` on
  `Install-Module`, `Install-PackageProvider`, `Install-Package`, `Update-Module` and `Uninstall-Module`,
  `-Confirm:$false` on `Register-PSRepository`, `-ErrorAction SilentlyContinue` on a probing cmdlet in a Win32
  detection or requirement script, `exit 1` for an exit code other than 0 or 1, `$env:ProgramW6432` for
  `$env:ProgramFiles`, `'ARM64|AMD64'` for `'AMD64'` as a `-match` pattern, `$PSScriptRoot` for `$PWD`, a
  `Get-Credential -Credential` call handed a credential that can only be one already built replaced by that
  credential, and a `Set-ExecutionPolicy` statement or a `#Requires -Version 7` line removed. An edit that
  would leave a broken statement is withheld and the finding stays: `Set-ExecutionPolicy` in a pipeline,
  `'AMD64'` compared with `-eq`, `$PWD.Path`. The `#Requires` finding now sits on its line rather than on
  the whole script.

### Changed

- CI: the Windows PowerShell 5.1 job runs the integration suite as well as the unit suites, so a 5.1 trap in the
  harness fails a pull request rather than a device run. Every test job writes its results as NUnit XML and the
  pwsh job its coverage as JaCoCo XML, uploaded as artifacts whether the job passes or fails.

- The in-box module table `IslModuleDependency` reports from is held against the Windows client the tests run
  on: every listed module must be under the host's system module paths, except the engine module and the seven
  a Home edition lacks, and nothing may be under the Windows module folder that the table or the test does not
  account for, Hyper-V and the container family being features a host may have turned on. The table
  was re-captured as SYSTEM on the lab device on 2026-10-06 and is unchanged.

- Validation kit: `Collect` moves its payload through the guest agent's file-read call in one
  reply, gzipped on the device before base64, instead of 179 guest exec calls of 100,000
  characters; scripts go in through the agent's file-write call, 30,000 characters per call
  instead of 1,200 (`Send-GuestFile`, `Receive-GuestFile` in `GuestAgent.ps1`). `Collect -Since`
  keeps only the probe records written from that time on. The round-7 experiment
  `REM-INSTALL-MODULE`, which hangs for its 60-minute timeout every hour and holds the lab's
  remediation runner, is no longer assigned.

- The cmdlets, parameters and values `IslPowerShell7Syntax` reports are one table
  (`Get-IslCoreOnlyFeature`), and a unit test holds every entry against both hosts as child
  processes: absent from Windows PowerShell 5.1, present in PowerShell 7, a value refused by the
  5.1 `ValidateSet` and taken by 7. The three entries above are what it found on its first run.

- `IslInteractiveCall` tells a `Get-Credential -Credential` call that cannot prompt from one that may:
  when every value the argument can hold is a credential, built by `[pscredential]::new()`, `New-Object`,
  `Import-Clixml`, a cast or a `[pscredential]` parameter, the finding is a note that says the call can go.
  A variable with any other source, a member or a call stays a warning.

- The release rehearsal (`Build/Publish-Module.ps1 -WhatIf`) measures the manifest's `Description` and the
  package's tags against the Gallery's 4,000-character limits, next to the `ReleaseNotes` check from 0.27.0.
  The tags counted are the ones the Gallery lists, the manifest's plus `PSModule`, the editions and two per
  exported command, so a new command costs about twice its name. The module contract test holds the same
  three limits, so a pull request fails before a release does.

- `Test-IntuneScript` runs about two and a half times faster: 91 ms a script against 233 ms for a 95-line
  detection, 60 scripts in 5.4 s against 14.0 s. Every rule walked the syntax tree itself, some once per
  command name they look for; the tree is now walked once per script and the nodes indexed by type and
  the commands by name, and the rules read the index. Findings are unchanged.

- `Get-IntuneAgentLog` and `Get-IntuneAgentTimeline` read a large log in a fraction of the time. On a 15 MB
  agent log of 80,000 entries: every entry in 30 s against 62 s; the entries of one policy, by `-Id`, in
  5 s against 25 s; `-EventName` with `-Last` in 12 s against 90 s; a timeline by id in 5 s against 26 s.
  The filters now run on the raw record before an entry is built, which was most of an entry's cost; the
  44 event patterns are one expression matched once per message instead of 44 statements; a rolled-over
  file last written before `-After` is not read at all. Results are unchanged.

- Every Graph request the tenant commands make is sent again when Graph throttles it (429) or is briefly
  unavailable (503, 504): after the `Retry-After` seconds when the header is there, after 2, 4 and 8 seconds
  when it is not, three times at most before the failure is thrown as it came. A pre-flight over a few hundred
  policies makes two requests per policy and meets the throttle.

### Fixed

- **`Test-IntuneDeployedScript` decided whether a group holds devices from its first 20 members.** A mixed group
  whose first page was all devices passed as a device group, and a user-context app assigned to it was flagged
  as never installing. The check now counts the group's members and the devices among them with two `$count`
  queries, so the whole group decides.

- **`Repair-IntuneScript` analyzed every script under the inferred context and architecture**, whatever the
  caller deployed to, because it had no `-Context`, `-Architecture` or `-EnforceSignatureCheck` to pass on.
  It takes the three now and hands them to both analyses, so its findings, fixes and `Remaining` count are
  the ones `Test-IntuneScript` gives for the same options.

- **`-Credential` found no session on Windows Home editions, and matched by name.** The session
  list came from parsing `query user`, which Home editions do not ship (every run there fell back
  to the stored-password task) and which prints localized text. Sessions now come from the owners
  of each desktop's `explorer.exe` and `sihost.exe` through CIM, and the account is matched by
  its SID when Windows resolves the credential's name, by the owner's name otherwise. Verified on
  this Home machine and on the joined lab device with the Entra user signed in.

- **The stored-password task was registered with the credential's name as given**, which the
  scheduler refuses for an Entra account's sign-in name ("No mapping between account names and
  security IDs"). It is registered for the name Windows gives the account. On the lab device such
  a task then never starts for an Entra account, with or without the "Log on as a batch job"
  right, so the refusal names that instead of the right.

- **`IslPowerShell7Syntax` listed three things that are not PowerShell 7-only.** `Switch-Process`
  exists on Linux and macOS only, so a script calling it fails on both Windows hosts;
  `Invoke-WebRequest -StatusCodeVariable` exists on neither host (only `Invoke-RestMethod` has
  it); `Get-ChildItem -FollowSymlink` has been in Windows PowerShell since 5.0. All three are
  gone from the rule.
## [0.27.0] - 2026-10-05

Fixes to the runtime harness and to four rules, each rule change backed by a tenth validation
round on the lab device. No command changes shape.

### Fixed

- **A user-context run started from PowerShell 7 loaded PowerShell 7's modules.** The 5.1 host
  inherited the session's `PSModulePath` and took `Microsoft.PowerShell.Management`, `Utility`
  and `Security` from PowerShell 7's folders: no `Cert:` drive, and `Get-AuthenticodeSignature`
  and `ConvertTo-SecureString` failed to load, so a script that works under the agent failed in
  the harness. The child now gets the session's path without the three folders PowerShell 7
  adds for itself. Runs started from Windows PowerShell, and the scheduled-task runs (SYSTEM,
  `-Credential`), are unchanged.
- A backtick line continuation in `Get-IslSetting`, the one left in the module since 0.6.0 said
  there were none.
- **`-Credential` did not find a Microsoft Entra account's session.** The launcher looked for
  the credential's user name, taken apart as text, in `query user`. Windows calls an Entra
  account `AzureAD\<display name without spaces, cut at 20 characters>`, which is neither the
  sign-in name nor a part of it, so a credential naming `user@domain` was refused ("No mapping
  between account names and security IDs") or fell back to the stored-password task. The
  launcher now asks Windows which account the credential means, finds the session by the name
  Windows gives it, registers the interactive task for that name and grants the run folder by
  SID. Verified on the joined lab device with the sign-in name, `AzureAD\<sign-in name>` and
  the Windows name (Findings, "The harness as another account").
- Under `-ErrorAction Stop` on Windows PowerShell 5.1, a refused grant on the run folder ended
  with `icacls`' bare line ("No mapping between account names and security IDs was done")
  instead of the message naming the account and the folder.
- **`Repair-IntuneScript` hid the mistake it was run on.** `return 1; exit 1` became
  `1; exit 0; exit 1`: the same behaviour, the exit the author wrote unreachable, and no finding
  left. A script-scope `return` with an exit other than 0 after it in the same block now carries
  no edit and stays reported; a `return` with nothing, or `exit 0`, after it is fixed as before.
- **`IslPowerShell7Syntax` gave the parse error's evidence for errors that are not parse errors.**
  A cmdlet or parameter only PowerShell 7 has, and `ForEach-Object -Parallel`, parse under 5.1:
  the call fails, the script carries on and a detection reaches its own exit 0, the opposite of
  the exit 1 the evidence described. The messages say so and cite the new experiments
  (REM-PS7-CMDLET, REM-PS7-PARAM, REM-PS7-PARALLEL); `#Requires -Version 7` cites its own
  (REM-PS7-REQUIRES).
- **`Out-File -Encoding utf8NoBOM` was in the rule's table and never matched**, filtered out by
  the code that read the table. It is a finding now, with what the agent did with it
  (REM-PS7-ENCODING). An empty `Rename-Item` entry is gone.
- **`IslInteractiveCall` called `Get-Credential -Credential $credential` an error**, although a
  credential that is already built is returned without a prompt (12 ms under the agent,
  REM-CRED-BUILT). It stays an error where it is sure to prompt (bare, with `-Message` or
  `-UserName`, or handed a literal name) and is a warning when handed anything else.

### Changed

- `IslContextIssue` reported every path from `D:\` to `Z:\` in a SYSTEM script as an unmapped
  drive, a warning. A SYSTEM detection saw a local `D:` and not the `X:` the signed-in user had
  mapped (REM-DRIVES-SYS), and the letter cannot say which of the two a script means, so the
  finding is now Information and says which case fails.
- Validation round 10 (Findings, "PowerShell 7 at run time, a built credential, and the drives
  SYSTEM sees"): seven remediations on the joined device, and `New-IslDriveFixture.ps1` in the kit
  for the drive state one of them reports on.
- Validation kit: `Collect` failed on a device payload in which one chunk had arrived as another
  chunk's text. The QEMU guest agent answers a status call with the oldest result it holds for a
  process id, and Windows reuses the ids. `GuestAgent.ps1` now carries the guest calls for the
  driver and `Invoke-LabGuestScript.ps1`: every command prints a marker of its own, a result
  without it is passed over, a result lost to a timed-out status call makes the command run
  again, and the payload is checked against the device's SHA-256.
- The README and `Get-IntuneAnalyzerRulePath`'s help say what `Invoke-ScriptAnalyzer -Severity`
  does with the custom rules: PSScriptAnalyzer 1.25.0 filters on the rule's registered severity,
  Warning for every custom rule, so `-Severity Error` returns none of the records and
  `-Severity Warning` all of them. They also describe the cache as it works: nested script
  blocks are skipped, and the cache serves the other rules at the root.
- The about topic named "a missing exit" among `Repair-IntuneScript`'s fixes; they are a
  script-scope return, the encoding and a padded requirement value.
- The manifest's `ReleaseNotes` keeps the newest three versions and points at this file for the
  rest. The Gallery refused the first 0.27.0 upload with a 400: the notes, every version since
  0.1.0, had passed its 10,600-character limit, and nothing local measured them. The release
  rehearsal (`Build/Publish-Module.ps1 -WhatIf`) now does.

## [0.26.0] - 2026-09-28

Every claim the module makes, in its README, help, about topic, rule reference, examples and
changelog, was checked against the code and by running it. What follows is what did not hold.

### Fixed

- **`-Settings` never reached the analysis.** `Test-IntuneDeployedScript` and
  `Compare-IntuneDeployedScript` overwrote their `Settings` parameter with a body-level
  `$settings` hashtable (variable names are case-insensitive) and then tested
  `$PSBoundParameters` inside a nested function, where it is that function's own. The
  pre-flight ran its normal settings-file search instead, and the drift compare ignored the
  hashtable. `Get-IntuneScriptHealth` forwarded the parameter to both, so it lost it too.
- **`-Id` on its own selected every policy** in the three Graph commands, because `-Name`
  defaults to `*` and selection was name or id. `-Id` alone now selects by id.
- **`Repair-IntuneScript -Path <folder> -WhatIf` returned nothing.** The folder was enumerated
  through `ForEach-Object -MemberName`, which honours `-WhatIf`. `Test-IntuneScript` had the
  same construct and returned no findings for a folder while `$WhatIfPreference` was set.
- **The encoding fix corrupted ANSI files.** A BOM-less file that was not UTF-8 was decoded as
  UTF-8 and written back with every non-ASCII character replaced by U+FFFD. Repair now reads
  such a file in the system ANSI code page, and `IslEncodingIssue` reports it as ANSI
  (Information) rather than as UTF-8 without a BOM.
- **A type declared in a directive earned the assumed-context note** and was called a portal
  default. A directive is a declaration; the note is for inferred types only.
- **A settings file's `ExcludeRule` beat an explicit `-IncludeRule`.** An explicit include now
  sets the file's exclusions aside; `-ExcludeRule` still adds to them.
- **`Should-PassIntuneAnalysis` failed on a pipeline of files**, joining their paths into one.
  It now analyzes every file and names the ones that fail.
- **SARIF:** every rule was given the level `warning`; it now carries the level of the most
  severe finding it produced in the log. A finding outside `-Root` was written as an escaped
  relative URI under the root; it is now an absolute file URI. A relative `-Path` was resolved
  against the process directory, as was `Get-IntuneScriptHealth -MarkdownPath`.
- **A missing script path** made the harness return a result with a made-up exit code instead
  of an error.
- **`Get-IntuneAgentTimeline -Id`** returned every timeline whose lines mentioned the id (a
  relationship report names two apps); it now returns the timeline whose own id it is. A
  relationship report is an outcome.
- **`Compare-IntuneDeployedScript`** compared content without regard to case, so a change in
  letter case only came back as "the bytes differ outside the UTF-8 text".
- **A user-context Win32 app assigned to All devices** was not flagged, only one assigned to a
  device group.
- **`Get-IntuneScriptHealth -SkipAnalysis`** called an unassigned policy Healthy, because the
  check read a finding. It now reads the assignments.
- **`IslFilterIssue`** called `-ne` and `-notIn` with a value no device reports "never matches";
  such a clause matches every device, and is reported so, as Information.
- **`IslInteractiveCall`** took a bare `-Confirm`, which forces the prompt, as silencing it.
- **`IslOutputIssue`** took `$ErrorActionPreference = 'Stop'` as guarding a probing cmdlet;
  Stop puts the miss on stderr, which is the failure the rule warns about.
- **`IslPowerShell7Syntax`** reported a `using module` the parser could not find as PowerShell 7
  syntax, and listed `Get-Process -CommandLine` and `New-TemporaryFile -Extension`, which exist
  on neither host.
- **`IslScriptSize`** called Win32 detection and requirement scripts remediations; it now names
  them and says the remediation limits are assumed for them, since only remediations and
  platform scripts were measured.
- **A stored-password task the scheduler never launches** made the harness wait out the whole
  timeout. For an account without the "Log on as a batch job" right the lab device no longer
  answers `0x80070569`; the task sits Ready with `0x00041303` ("has not run yet") and no error
  anywhere. Five seconds of that is now reported as the refusal, with the same hint.
- **`Test-IntuneScript -EnforceSignatureCheck:$false`** was not explicit, so a tenant script's
  own directive could turn the check on under the pre-flight.
- A typo in the `IslContextIssue` message; the AgentTimeline `Duration` column dropped days;
  the workflow template's runtime job did not split a comma-separated `SCRIPT_PATHS`.

### Changed

- The reporting lag in `Get-IntuneScriptHealth`'s help is the measured one: a remediation's
  changed result reaches Graph with the agent's next hourly report batch (65 minutes after the
  run on 2026-09-29), a platform script's in 2-8 s, an app's in 30-39 s; an unchanged result is
  not re-reported, so `lastStateUpdateDateTime` is the last change. `Get-IntuneAgentTimeline`'s
  help gave the remediation report codes wrong: 3 is no issue, 4 is the remediation having run
  (fixed or not), 5 is a detection script failure.
- The rule reference keeps literal names such as `$PSScriptRoot` in a message instead of
  replacing them with `<value>`.
- The manifest description names the whole module; the README's links into the repository are
  absolute, since the README ships in the package and `docs/` and `Validation/` do not.
- Help corrections throughout: what each result carries (`RunAs`, `IntuneError` as the stderr
  tail, `SignatureStatus` always present), the complete status lists, the events
  `Get-IntuneAgentLog` names, the Id rule, what `-SkipRegistry` leaves out, the ARM64 note on
  the x64 default, the base requirements `Test-IntuneWin32Requirement` covers, how names are
  matched and which local files count as `NotInTenant`, the Attention rules, and the
  `Applied` count under `-WhatIf`.

## [0.25.0] - 2026-09-28

The first release from this repository, and the first published to the PowerShell Gallery.
Nothing any command does has changed.

### Added

- **Build and release tooling.** `Build/Build-Help.ps1` gained `-ValidateOnly` for the pull
  request gate; `Build/Publish-Module.ps1` stages an allowlist of shipping files, proves the
  staged copy imports, analyzes a sample detection script, ships its PSScriptAnalyzer rules and
  serves its help, and publishes. Releases run from a `v*` tag through
  `.github/workflows/release.yml`.
- **CI** runs PSScriptAnalyzer and the 115-character line limit, the suites shuffled with an 80%
  coverage gate on PowerShell 7, the unit suites on Windows PowerShell 5.1 and on Windows on
  ARM, and on Linux fails when the help Markdown is invalid, the committed MAML or rule
  reference is stale, or `Get-Help` is not served on a case-sensitive filesystem.
- **`Get-Help <command> -Online`** opens the command's Markdown page on GitHub: every help file
  carries its `HelpUri` and the compiled MAML lists it as the Online Version.
- `CHANGELOG.md`, `LICENSE` and the mirrored PowerShell standards.

### Changed

- The build scripts moved from the module root to `Build/`; the manifest's project and license
  URIs point at this repository, and the README installs from the Gallery.

## [0.24.0] - 2026-09-28

### Added

- `about_IntuneScriptLab` (`Get-Help about_IntuneScriptLab`) explains the evidence model, the
  script types and every command.
- `docs/Rules.md` is generated from the rule files by `Build-RuleReference.ps1`, one row per
  finding with its evidence and experiment ids, and a unit test keeps it current.

### Changed

- The validation kit's scripts no longer use backtick line continuations.

## [0.23.0] - 2026-09-28

### Added

- `Get-IntuneAgentTimeline` tells one policy's or app's story from the named log lines: steps,
  duration, launches, last result.
- `Export-IntuneAgentDiagnostic` packs the logs, the registry state, the device facts and the
  parsed events and timelines into one zip.
- The event table gains the relationship lines: `AppSubgraph`, `AppSubgraphSkipped`,
  `AppRelationshipReport`, `AppDependencyToast`, `AppNoIntent`, `AppDownload`.

### Fixed

- `Get-IntuneAgentLog` takes the first non-empty GUID as the id, so a userless check-in no
  longer hides the policy id.

## [0.22.0] - 2026-09-28

### Added

- `Get-IntuneScriptHealth` puts the findings, the drift, the assignment and what the devices
  reported (remediation and platform script run summaries, app install counts from the
  `AppInstallStatusAggregate` export) on one line per policy with a Health verdict and its
  reasons, and writes the same as Markdown with `-MarkdownPath`.

## [0.21.0] - 2026-09-28

### Added

- Assignment sanity (validation round 9): `Test-IntuneDeployedScript` warns about a policy with
  no assignment or only exclusions (never resolved by any device), notes a run-once schedule
  whose time has passed (runs once at the fetch on a device that has not run it) and a
  user-context script assigned to devices (skipped on Entra registered devices).
- `Validation/Invoke-AssignmentProbe.ps1` creates the round's policies.

## [0.20.0] - 2026-09-28

### Added

- `Compare-IntuneDeployedScript` compares every script a tenant's remediations, platform scripts
  and Win32 apps carry with its local copy byte for byte (found by convention under `-Path` or
  named through `-Map`), reporting the BOM, line endings, whitespace and content apart, a
  directive or settings file against the policy's run-as, bitness and signature check, and
  policies without a local file, ambiguous matches and local files the tenant has no script for
  as states of their own.

## [0.19.0] - 2026-09-28

### Added

- The Enrollment Status Page: `Get-IntuneAgentLog` names the page's phases, selected apps,
  registrations, tracked install states and completion (`ScriptEspPhase`, `EspPhase`,
  `EspAppsSelected`, `EspAppRegistered`, `EspAppState`, `EspPhaseComplete`, `EspComplete`,
  `EspNontrackedCheckin`, `UserlessCheckin`), from an Autopilot run recorded in Findings.
- The platform-script and remediation help say where each script type runs relative to the page.
- `Validation/Get-IslEspEvidence.ps1` collects the evidence from a lab device.

## [0.18.1] - 2026-09-27

### Fixed

- Verified on the lab device: the interactive task reproduces the agent's user-context launch; a
  stored-password task the scheduler refuses (`0x80070569`, no "Log on as a batch job" right)
  is reported at once instead of at the timeout.

## [0.18.0] - 2026-09-27

### Added

- `-Credential` on the five `Invoke-Intune*Test` commands runs the script as that account
  through a scheduled task, in the account's own session when it has one (the way the agent
  runs user-context scripts as the signed-in user) or with a stored-password logon in session 0
  otherwise; results carry `RunAs`.
- `Validation/New-IslHarnessUser.ps1` creates the lab account.

## [0.17.0] - 2026-09-27

### Added

- `Test-IntuneAssignmentFilter` parses a filter rule the way the service's `validateFilter`
  accepts and refuses it and evaluates it against this device or a described one with the
  matching the service's filter evaluator showed (case-insensitive, trimmed values, `and`
  before `or`, numeric versions, a missing value as empty).
- `Test-IntuneDeployedScript` reads the filter on every assignment and flags a clause no Windows
  device can match (`IslFilterIssue`).

## [0.16.0] - 2026-09-27

### Added

- Three rules from a seventh validation round: `IslExecutionPolicyCall` (the agent launches with
  Bypass), `IslModuleDependency` (modules outside the SYSTEM session's in-box list, and gallery
  installs inside a script) and `IslScriptSize` (the documented 200 KB against what the service
  accepts and refuses).

## [0.15.0] - 2026-09-27

### Added

- `Repair-IntuneScript` applies the mechanical, behaviour-preserving fixes: a script-scope
  `return` becomes the `exit 0` it implied (with its value written first), a UTF-16 or BOM-less
  non-ASCII file becomes UTF-8 with a BOM, a padded requirement value is trimmed; findings carry
  the edit as `Fix`, and `-WhatIf` previews.

## [0.14.0] - 2026-09-27

### Added

- `Export-IntuneFindingSarif` writes findings as a SARIF 2.1.0 log (rule entries from the rules'
  help, relative paths, in-source suppressions); the CI gate takes `-SarifPath` and the workflow
  template uploads it to code scanning on request.

## [0.13.0] - 2026-09-27

### Added

- `Suppress=Rule` in the directive comment silences a rule for the file, the next line or its
  own line (`Test-IntuneScript -IncludeSuppressed` shows them; findings carry `Suppressed`).
- `IntuneScriptLab.settings.psd1` next to the scripts sets exclusions, severity overrides and
  the default type, context, architecture and signature check, below parameters and directives;
  `-Settings` on `Test-IntuneScript`, `Test-IntuneDeployedScript` and the CI gate.

## [0.12.0] - 2026-09-27

### Added

- `Examples/Invoke-IntuneScriptGate.ps1` runs the analysis for a build with GitHub annotations, a
  job summary and an exit code at a chosen severity; `Examples/intune-script-gate.yml` is the
  workflow to copy into a repository of Intune scripts.

## [0.11.0] - 2026-09-27

### Added

- `Test-IntuneDeployedScript` reads the tenant's remediations, platform scripts and Win32 apps
  through the caller's Microsoft.Graph session and runs the rules on every script with the
  policy's own run-as, bitness and signature settings, plus the file `doesNotExist` rule, the
  user-context app on a device group and the detect-only remediation.

## [0.10.0] - 2026-09-27

### Added

- The analysis as PSScriptAnalyzer custom rules (`PSScriptAnalyzer/IntuneScriptLab.Rules.psm1`,
  one `Measure-Isl*` function per rule) for `Invoke-ScriptAnalyzer -CustomRulePath`, with
  `Get-IntuneAnalyzerRulePath` for the path.
- The daily remediation observed over four days, and the drift of the hourly schedule.

## [0.9.0] - 2026-09-25

### Added

- `Get-IntuneAgentLog`: the agent's four CMTrace logs as objects, merged in time order, with the
  events the validation rounds identified (policy fetches, remediation schedule, start and
  verdict, Win32 applicability, detection, rule evaluation, install and report, AgentExecutor
  exit codes and output) and filters by log, id, event, level, time and pattern.

## [0.8.0] - 2026-09-25

### Added

- `-DependsOn` and `-Supersedes` on `Invoke-IntuneWin32AppTest` run the child-first install, the
  detect-only block and the replace uninstall the way the agent was observed to.

### Changed

- A detect-only remediation is one created without a remediation script, not an assignment
  setting.

## [0.7.0] - 2026-09-24

### Added

- `Test-IntuneWin32Requirement` with the observed applicability texts and codes;
  `-InstallContext` on `Invoke-IntuneWin32AppTest`; the 8-hour script policy cadence; from a
  round of tenant experiments on requirements, filters, dependencies, supersedence and MSI
  packages.

## [0.6.0] - 2026-09-24

### Added

- Win32 file, registry and MSI rules: `Test-IntuneWin32Rule`, multi-rule detection and an
  uninstall flow in `Invoke-IntuneWin32AppTest`, the enforced signature check on detection
  (`-EnforceSignatureCheck`, `IslSignatureIssue`), the platform-script retry limit, all from a
  round of tenant experiments.

### Changed

- No backtick line continuations anywhere in the module.

## [0.5.0] - 2026-09-23

### Added

- Win32 requirement rules: `Invoke-IntuneRequirementTest`, `Should-BeIntuneApplicable`,
  `Should-NotBeIntuneApplicable` and requirement checks in `IslOutputIssue`, from a round of
  tenant experiments; folder-aware type inference; PlatyPS help.

### Changed

- Harness `-Context` value `User` (was `CurrentUser`).

## [0.4.0] - 2026-09-23

### Added

- Pester 6.2 assertions: `Should-HaveIntuneStatus`, `Should-BeIntuneDetected`,
  `Should-NotBeIntuneDetected`, `Should-HaveIntuneRunState`, `Should-PassIntuneAnalysis`; a test
  suite template.

## [0.3.0] - 2026-09-23

### Added

- SYSTEM context via scheduled task; `Invoke-IntuneWin32AppTest` (detect, install, detect).

## [0.2.0] - 2026-09-23

### Added

- Runtime harness (current user) with x86/x64/arm64 host switching.

## [0.1.0] - 2026-09-23

### Added

- Static rules: `Test-IntuneScript`.

[Unreleased]: https://github.com/fadwen/IntuneScriptLab/compare/v0.35.0...HEAD
[0.35.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.34.0...v0.35.0
[0.34.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.33.0...v0.34.0
[0.33.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.32.0...v0.33.0
[0.32.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.28.0...v0.29.0
[0.28.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.27.0...v0.28.0
[0.27.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.26.0...v0.27.0
[0.26.0]: https://github.com/fadwen/IntuneScriptLab/compare/v0.25.0...v0.26.0
[0.25.0]: https://github.com/fadwen/IntuneScriptLab/releases/tag/v0.25.0
