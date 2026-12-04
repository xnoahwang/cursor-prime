#Requires -Version 5.1
<#
.SYNOPSIS
    Repo consistency checks for cursor-prime. Run before every release.

.DESCRIPTION
    Does not change the repo or the real profile. Checks that the version
    string agrees across install.ps1, AGENTS.md and README.md; that every
    payload\commands\*.md is named in the install message, AGENTS.md and
    README.md; that every /command the rules name is shipped; that the
    optional hook parses and answers ask/allow correctly;
    that the PowerShell scripts have no syntax errors; and that install /
    reinstall / uninstall keep other tools' hooks, against a temp profile.
    Also checks that the plan is a markdown heading ## Plan, not an instruction
    to emit a <plan> tag. Does not judge the rest of the rule wording.

    Exit 0 when every check passes, 1 when any check fails.

.PARAMETER Root
    Repo root to check. Defaults to the parent of this script's folder.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\check.ps1
#>
[CmdletBinding()]
param(
    [string]$Root
)

$ErrorActionPreference = 'Stop'
# PowerShell 5.1 leaves $PSScriptRoot empty inside param() defaults.
if (-not $Root) { $Root = Split-Path $PSScriptRoot -Parent }
$script:Failed = 0

function Pass ($m) { Write-Host "[cursor-prime] PASS  $m" -ForegroundColor Green }
function Fail ($m) { Write-Host "[cursor-prime] FAIL  $m" -ForegroundColor Red; $script:Failed++ }

# Missing files are reported as FAIL with the path instead of aborting, so one run lists every problem.
function Read-RepoFile([string]$Rel) {
    $path = Join-Path $Root $Rel
    if (-not (Test-Path $path)) { Fail "missing file: $Rel"; return $null }
    return Get-Content $path -Raw -Encoding UTF8
}

$install = Read-RepoFile 'install.ps1'
$agents  = Read-RepoFile 'AGENTS.md'
$readme  = Read-RepoFile 'README.md'

# --- Version agrees everywhere it is written ---
if ($install -and $agents -and $readme) {
    $found = [ordered]@{}
    if ($install -match "version\s*=\s*'(\d+\.\d+\.\d+)'") { $found['install.ps1 manifest'] = $Matches[1] }
    if ($readme -match '(?m)^### v(\d+\.\d+\.\d+)') { $found['README newest changelog'] = $Matches[1] }
    # The line names the version whose plugin rule replaces the paste; its changelog must say to delete the old one.
    if ($readme -match 'plugin rule replaces the paste as of \*\*v(\d+\.\d+\.\d+)\*\*') {
        $repaste = $Matches[1]
        $section = [regex]::Match($readme, '(?ms)^### v' + [regex]::Escape($repaste) + '\s*$(.*?)(?=^### |\z)').Groups[1].Value
        if ($repaste -ne $found['install.ps1 manifest']) { Fail "README plugin line points at v$repaste, but install.ps1 is $($found['install.ps1 manifest'])" }
        elseif ($section -match 'Delete the pasted User Rule') { Pass "README plugin line points at v$repaste, whose changelog says to delete the pasted rule" }
        else { Fail "README plugin line points at v$repaste, but that changelog entry does not say to delete the pasted rule" }
    } else { Fail 'README plugin line (plugin rule replaces the paste as of **vX**) not found' }
    # Not \b: it would skip "v0.3.8", since "v0" has no word boundary.
    $agentsVersions = [regex]::Matches($agents, '(?<![\d.])\d+\.\d+\.\d+(?![\d.])') | ForEach-Object { $_.Value } | Sort-Object -Unique
    $found['AGENTS.md'] = ($agentsVersions -join ',')

    $expected = $found['install.ps1 manifest']
    if (-not $expected) {
        Fail 'version: no manifest version in install.ps1'
    } elseif ($found.Count -lt 3) {
        Fail "version: could not locate every version string (found: $(($found.Keys) -join ', '))"
    } else {
        $bad = $found.GetEnumerator() | Where-Object { $_.Value -ne $expected }
        if ($bad) { $bad | ForEach-Object { Fail "version: $($_.Key) = $($_.Value), expected $expected" } }
        else { Pass "version $expected agrees in install.ps1, AGENTS.md, README.md" }
    }
}

# --- Every shipped command is announced ---
$cmdDir = Join-Path $Root 'payload\commands'
if (-not (Test-Path $cmdDir)) {
    Fail 'missing folder: payload\commands'
} elseif ($install -and $agents -and $readme) {
    $installLine = ($install -split "`n" | Where-Object { $_ -match 'Installed one skill per command' }) -join ' '
    $agentsLine  = ($agents  -split "`n" | Where-Object { $_ -match 'Installed global slash commands' }) -join ' '
    $names = Get-ChildItem $cmdDir -Filter '*.md' -File | ForEach-Object { $_.BaseName }
    $missing = @()
    foreach ($n in $names) {
        if ($installLine -notmatch "/$([regex]::Escape($n))\b") { $missing += "install.ps1 message lacks /$n" }
        if ($agentsLine  -notmatch "/$([regex]::Escape($n))\b") { $missing += "AGENTS.md install step lacks /$n" }
        if ($readme -notmatch "``/$([regex]::Escape($n))``")     { $missing += "README.md lacks ``/$n``" }
    }
    if ($missing) { $missing | ForEach-Object { Fail "commands: $_" } }
    else { Pass "commands: all $($names.Count) named in install.ps1, AGENTS.md, README.md" }
}

# --- The plugin ships every command as a skill, and its version matches ---
$pluginManifest = Read-RepoFile 'payload\plugin\.cursor-plugin\plugin.json'
$descJson = Read-RepoFile 'payload\plugin\skill-descriptions.json'
if ($pluginManifest -and $descJson -and $install -and (Test-Path $cmdDir)) {
    try {
        $pj = $pluginManifest | ConvertFrom-Json
        $dj = $descJson | ConvertFrom-Json
        $installVer = if ($install -match "version\s*=\s*'(\d+\.\d+\.\d+)'") { $Matches[1] } else { '' }
        if ($pj.version -eq $installVer) { Pass "plugin.json version $installVer" }
        else { Fail "plugin.json version is $($pj.version), expected $installVer" }
        $descNames = @($dj.PSObject.Properties.Name | Sort-Object)
        $cmdNames = @(Get-ChildItem $cmdDir -Filter '*.md' -File | ForEach-Object { $_.BaseName } | Sort-Object)
        if (-not (Compare-Object $descNames $cmdNames)) { Pass "skill descriptions match all $($cmdNames.Count) commands" }
        else { Fail "skill descriptions [$($descNames -join ', ')] vs commands [$($cmdNames -join ', ')]" }
    } catch { Fail "plugin files do not parse: $($_.Exception.Message)" }
    $wish = Read-RepoFile 'payload\plugin\skills\wish\SKILL.md'
    if ($wish -and $wish -match '全面打磨') { Pass 'wish skill names its trigger' }
    else { Fail 'wish skill missing, or it does not name its trigger' }
}

# --- The Stretch field is the same sentence in the rule and in /plan ---
$behaviorText = Read-RepoFile 'payload\behavior.mdc'
$planText = Read-RepoFile 'payload\commands\plan.md'
function Get-StretchBullet([string]$Text) {
    $line = @($Text -split "`r?`n" | Where-Object { $_ -match '\*\*Stretch\*\*' } | Select-Object -First 1)
    if (-not $line) { return '' }
    return (($line -replace '^\s*-\s*', '')).Trim()
}
$stretchRule = Get-StretchBullet $behaviorText
$stretchPlan = Get-StretchBullet $planText
if ($stretchRule -and ($stretchRule -eq $stretchPlan)) { Pass 'Stretch bullet in /plan matches payload\behavior.mdc' }
elseif (-not $stretchRule -or -not $stretchPlan) { Fail 'Stretch bullet missing from behavior.mdc or /plan' }
else { Fail 'Stretch bullet in /plan does not match payload\behavior.mdc' }

# --- The same failure becomes a durable check, same sentence in the rule and /iterate ---
$iterateText = Read-RepoFile 'payload\commands\iterate.md'
$repeat = 'If the **same failure** shows up again, add a check that would have caught it (test, lint, types, or one line in `AGENTS.md`) before another chat reminder.'
if ($behaviorText -and $iterateText -and $behaviorText.Contains($repeat) -and $iterateText.Contains($repeat)) {
    Pass 'repeated failure: behavior.mdc matches /iterate'
} else {
    Fail 'repeated failure: behavior.mdc and /iterate do not share the same-failure check sentence'
}

# --- The plan is markdown. An HTML <plan> tag collapses it in chat. ---
# Backticks may wrap the tag in the source. "Do not wrap ... <plan>" is allowed.
$emitPlanTag = [regex]'(?i)(output|prints|outputs|confirm|after) (a |the )?(single |normal )?`?<plan>`?|Inside the `?<plan>`?|before the `?<plan>`?|the `?<plan>`? must|First output the `?<plan>`?'
$planFormatFiles = @(
    'payload\behavior.mdc',
    'payload\commands\plan.md',
    'payload\commands\debug.md',
    'payload\commands\grill.md',
    'payload\plugin\skills\wish\SKILL.md',
    'AGENTS.md'
)
$formatProblems = @()
foreach ($rel in $planFormatFiles) {
    $text = Read-RepoFile $rel
    if (-not $text) { continue }
    if ($emitPlanTag.IsMatch($text)) { $formatProblems += "$rel still tells the agent to emit a <plan> tag" }
    # Backticked `## Plan` only. A heading such as "## Plan Gate" must not satisfy this.
    if ($text -notmatch '`## Plan`') { $formatProblems += "$rel does not name the markdown heading ## Plan" }
}
$readmeBeforeLog = if ($readme) { ($readme -split '(?m)^## Changelog', 2)[0] } else { $null }
if (-not $readmeBeforeLog) { $formatProblems += 'README.md missing before the changelog' }
else {
    if ($emitPlanTag.IsMatch($readmeBeforeLog)) { $formatProblems += 'README.md (above the changelog) still tells the agent to emit a <plan> tag' }
    if ($readmeBeforeLog -notmatch '`## Plan`') { $formatProblems += 'README.md (above the changelog) does not name the markdown heading ## Plan' }
}
if ($behaviorText -notmatch 'Do not wrap the plan in `<plan>`') { $formatProblems += 'behavior.mdc does not forbid wrapping the plan in a <plan> tag' }
if ($planText -notmatch 'Do not wrap it in `<plan>`') { $formatProblems += 'plan.md does not forbid wrapping the plan in a <plan> tag' }
if ($formatProblems) { $formatProblems | ForEach-Object { Fail "plan format: $_" } }
else { Pass 'plan format: markdown ## Plan, and no instruction to emit a <plan> tag' }

# --- Every command the rules point to exists ---
# The rules are plugin text. A .mdc filename inside them would point at nothing in the user's project.
$externalCommands = @('poteto-mode')
$ruleFiles = @('payload\behavior.mdc', 'payload\maintainability.mdc')
if (Test-Path $cmdDir) { $ruleFiles += Get-ChildItem $cmdDir -Filter '*.md' -File | ForEach-Object { "payload\commands\$($_.Name)" } }
$refProblems = @()
foreach ($rel in $ruleFiles) {
    $text = Read-RepoFile $rel
    if (-not $text) { continue }
    $refs = @([regex]::Matches($text, '`/([a-z][a-z0-9-]*)`') | ForEach-Object { $_.Groups[1].Value }) +
            @([regex]::Matches($text, '~/\.cursor/commands/([a-z0-9-]+)\.md') | ForEach-Object { $_.Groups[1].Value })
    foreach ($r in ($refs | Sort-Object -Unique)) {
        if ($externalCommands -notcontains $r -and -not (Test-Path (Join-Path $cmdDir "$r.md"))) { $refProblems += "$rel names /$r, which payload\commands does not ship" }
    }
    if ($text -match '(behavior|maintainability)\.mdc') { $refProblems += "$rel names $($Matches[0]) as a file" }
    if ($text -match '~/\.cursor/commands/') { $refProblems += "$rel points at ~/.cursor/commands/, which install.ps1 does not create" }
}
if ($refProblems) { $refProblems | ForEach-Object { Fail "references: $_" } }
else { Pass "references: every command named in $($ruleFiles.Count) rule files exists" }

# --- Optional hook parses and answers correctly ---
$hooksJson = Read-RepoFile 'payload\hooks\hooks.json'
if ($hooksJson) {
    try { $null = $hooksJson | ConvertFrom-Json; Pass 'hooks.json parses' }
    catch { Fail "hooks.json does not parse: $($_.Exception.Message)" }
}
$guard = Join-Path $Root 'payload\hooks\guard-destructive.ps1'
if (Test-Path $guard) {
    $askCases = @(
        'git reset --hard', 'git push --force', 'git push origin main -f', 'git push --force-with-lease',
        'git clean -fd', 'git clean -xfd', 'git clean -f -d', 'git checkout -- .', 'git restore .',
        'git branch -D main', 'git stash drop', 'git stash clear',
        'Remove-Item -Recurse -Force x', 'Remove-Item x -Force -Recurse', 'ri x -r -fo',
        'rm -rf x', 'rm -fr x', 'rm -r -f x', 'rd /s /q x', 'rmdir /s /q x', 'del /f /s x', 'del /s /q x'
    )
    $allowCases = @(
        'git status', 'git push', 'git restore --staged x', 'git branch -d main', 'git clean -n',
        'Remove-Item x -Force', 'Remove-Item x -Recurse', 'Remove-Item x -ErrorAction SilentlyContinue -Force',
        'rm x', 'Get-ChildItem -Recurse -Filter *.md'
    )
    $cases = @($askCases | ForEach-Object { @{ Command = $_; Expect = 'ask' } }) + @($allowCases | ForEach-Object { @{ Command = $_; Expect = 'allow' } })
    $wrong = @()
    foreach ($c in $cases) {
        $stdin = @{ command = $c.Command } | ConvertTo-Json -Compress
        $raw = $stdin | powershell -NoProfile -ExecutionPolicy Bypass -File $guard
        try { $got = ($raw | ConvertFrom-Json).permission } catch { $got = "non-JSON output: $raw" }
        if ($got -ne $c.Expect) { $wrong += "'$($c.Command)' -> $got, expected $($c.Expect)" }
    }
    if ($wrong) { $wrong | ForEach-Object { Fail "guard: $_" } }
    else { Pass "guard: $($askCases.Count) destructive commands ask, $($allowCases.Count) safe ones allow" }
} else {
    Fail 'missing file: payload\hooks\guard-destructive.ps1'
}

# --- PowerShell scripts have no syntax errors ---
foreach ($rel in 'install.ps1', 'uninstall.ps1', 'payload\hooks\guard-destructive.ps1') {
    $path = Join-Path $Root $rel
    if (-not (Test-Path $path)) { Fail "missing file: $rel"; continue }
    $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$errors)
    if ($errors) { Fail "syntax: $rel - $($errors[0].Message)" } else { Pass "syntax: $rel" }
}

# --- Sandbox round trip: install / reinstall / uninstall against a fake profile ---
# USERPROFILE, HOME and GIT_CONFIG_GLOBAL point at a temp folder, and a fake
# security-audit marker skips npx, so the real profile and git config are not touched.
# install.ps1 writes the User Rules text to the sandbox's ~/.cursor-prime-user-rules.txt.

function Get-HookCommands([string]$Path) {
    if (-not (Test-Path $Path)) { return @() }
    $config = Get-Content $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    return @(foreach ($evt in $config.hooks.PSObject.Properties) { foreach ($e in $evt.Value) { "$($evt.Name)|$($e.command)" } })
}

function Invoke-Sandboxed([string]$Sandbox, [string]$Script, [string[]]$ScriptArgs, [string]$PathOverride) {
    $saved = @{ USERPROFILE = $env:USERPROFILE; HOME = $env:HOME; GIT_CONFIG_GLOBAL = $env:GIT_CONFIG_GLOBAL; PATH = $env:PATH }
    # PowerShell 5.1 turns a failing script's stderr into a terminating error under 'Stop'; a failed install is a result here.
    $ErrorActionPreference = 'Continue'
    try {
        $env:USERPROFILE = $Sandbox
        $env:HOME = $Sandbox
        $env:GIT_CONFIG_GLOBAL = Join-Path $Sandbox '.gitconfig'
        if ($PathOverride) { $env:PATH = $PathOverride }
        $script:LastSandboxOutput = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root $Script) @ScriptArgs 2>&1 | Out-String)
        return $LASTEXITCODE
    } finally {
        foreach ($k in $saved.Keys) { Set-Item "env:$k" -Value $saved[$k] -ErrorAction SilentlyContinue }
        if ($null -eq $saved.HOME) { Remove-Item env:HOME -ErrorAction SilentlyContinue }
        if ($null -eq $saved.GIT_CONFIG_GLOBAL) { Remove-Item env:GIT_CONFIG_GLOBAL -ErrorAction SilentlyContinue }
    }
}

function New-Sandbox {
    $dir = Join-Path $env:TEMP "prime-sandbox-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
    $marker = Join-Path $dir '.agents\skills\security-audit'
    New-Item -ItemType Directory -Force -Path $marker, (Join-Path $dir '.cursor\commands') | Out-Null
    Set-Content (Join-Path $marker 'SKILL.md') 'sandbox marker'
    return $dir
}

function Assert-That([bool]$Condition, [string]$Message) { if ($Condition) { Pass $Message } else { Fail $Message } }

$realHooks = Join-Path $env:USERPROFILE '.cursor\hooks.json'
$realHooksHash = if (Test-Path $realHooks) { (Get-FileHash $realHooks).Hash } else { 'absent' }
$realExcludes = git config --global --get core.excludesfile 2>$null

$guardHook = 'beforeShellExecution|powershell -NoProfile -ExecutionPolicy Bypass -File ./hooks/guard-destructive.ps1'
$foreign = 'preToolUse|foreign-tool hook'

# Scenario A: another tool's hook and a stale command from an older version already exist.
$sb = New-Sandbox
try {
    $hooksPath = Join-Path $sb '.cursor\hooks.json'
    Set-Content $hooksPath '{"version":1,"hooks":{"preToolUse":[{"command":"foreign-tool hook","matcher":"Shell"}]}}'
    $stale = Join-Path $sb '.cursor\commands\loop.md'
    Set-Content $stale 'old command'
    $staleRule = Join-Path $sb '.cursor\rules\behavior.mdc'
    New-Item -ItemType Directory -Force (Split-Path $staleRule) | Out-Null
    Set-Content $staleRule 'old rule copy'
    [pscustomobject]@{
        name = 'cursor-prime'; version = '0.0.0'
        files = @([pscustomobject]@{ path = $stale; backup = $null }, [pscustomobject]@{ path = $staleRule; backup = $null })
        git_config = [pscustomobject]@{ key = 'core.excludesfile'; set_to = 'x'; previous = $null }
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $sb '.cursor-prime-manifest.json')

    $code = Invoke-Sandboxed $sb 'install.ps1' @('-Force', '-WithHooks')
    $cmds = Get-HookCommands $hooksPath
    Assert-That ($code -eq 0) "sandbox A: install -WithHooks exits 0 (got $code)"
    Assert-That (-not (Test-Path $stale) -and -not (Test-Path $staleRule)) 'sandbox A: stale command and old rules/behavior.mdc copy removed'
    Assert-That (($cmds -contains $foreign) -and ($cmds -contains $guardHook)) 'sandbox A: foreign hook kept, guard merged in'

    $null = Invoke-Sandboxed $sb 'install.ps1' @('-Force', '-WithHooks')
    $cmds = Get-HookCommands $hooksPath
    Assert-That ((@($cmds | Where-Object { $_ -eq $guardHook }).Count -eq 1) -and ($cmds -contains $foreign)) 'sandbox A: reinstall adds no duplicate guard'

    $code = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    $cmds = Get-HookCommands $hooksPath
    Assert-That ($code -eq 0) "sandbox A: uninstall exits 0 (got $code)"
    Assert-That ((Test-Path $hooksPath) -and ($cmds -contains $foreign) -and -not ($cmds -contains $guardHook)) 'sandbox A: uninstall keeps foreign hook, removes guard'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario B: no hooks.json before install; uninstall should leave none behind.
$sb = New-Sandbox
try {
    $hooksPath = Join-Path $sb '.cursor\hooks.json'
    $null = Invoke-Sandboxed $sb 'install.ps1' @('-WithHooks')
    Assert-That ((Get-HookCommands $hooksPath) -contains $guardHook) 'sandbox B: install creates hooks.json with guard'
    $manifestRepo = (Get-Content (Join-Path $sb '.cursor-prime-manifest.json') -Raw | ConvertFrom-Json).repo
    Assert-That ($manifestRepo -eq $Root) 'sandbox B: manifest records the clone path as repo'
    $plugin = Join-Path $sb '.cursor\plugins\local\cursor-prime'
    $planSkill = Get-Content (Join-Path $plugin 'skills\plan\SKILL.md') -Raw -ErrorAction SilentlyContinue
    Assert-That ((Test-Path (Join-Path $plugin 'rules\behavior.mdc')) -and (([string]$planSkill) -match 'literal word')) 'sandbox B: plugin installs the rule and generates the plan skill from the command'
    Assert-That (-not (Test-Path (Join-Path $sb '.cursor\rules\behavior.mdc'))) 'sandbox B: no ~/.cursor/rules/behavior.mdc copy'
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    Assert-That (-not (Test-Path $hooksPath)) 'sandbox B: uninstall deletes the hooks.json it created'
    Assert-That (-not (Test-Path $plugin)) 'sandbox B: uninstall removes the plugin directory'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario D: reinstall without -WithHooks keeps the earlier hook and uninstall still removes it.
$sb = New-Sandbox
try {
    $hooksPath = Join-Path $sb '.cursor\hooks.json'
    $guardScript = Join-Path $sb '.cursor\hooks\guard-destructive.ps1'
    $null = Invoke-Sandboxed $sb 'install.ps1' @('-WithHooks')
    $null = Invoke-Sandboxed $sb 'install.ps1' @('-Force')
    Assert-That ($script:LastSandboxOutput -notmatch 'Removed stale') 'sandbox D: plain reinstall reports nothing stale'
    Assert-That ((Test-Path $guardScript) -and ((Get-HookCommands $hooksPath) -contains $guardHook)) 'sandbox D: -Force without -WithHooks keeps the installed guard'
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    Assert-That (-not (Test-Path $guardScript) -and -not (Test-Path $hooksPath)) 'sandbox D: uninstall still removes the carried-forward guard'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario C: manifest from before the merge change lists hooks.json as a whole file.
$sb = New-Sandbox
try {
    $hooksPath = Join-Path $sb '.cursor\hooks.json'
    $legacyHooks = '{"version":1,"hooks":{"preToolUse":[{"command":"foreign-tool hook"}],' +
        '"beforeShellExecution":[{"command":"powershell -NoProfile -ExecutionPolicy Bypass -File ./hooks/guard-destructive.ps1"}]}}'
    Set-Content $hooksPath $legacyHooks
    [pscustomobject]@{
        name = 'cursor-prime'; version = '0.3.7'; files = @([pscustomobject]@{ path = $hooksPath; backup = "$hooksPath.bak.old" })
        git_config = [pscustomobject]@{ key = 'core.excludesfile'; set_to = 'x'; previous = $null }
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $sb '.cursor-prime-manifest.json')
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    $cmds = Get-HookCommands $hooksPath
    Assert-That ((Test-Path $hooksPath) -and ($cmds -contains $foreign) -and -not ($cmds -contains $guardHook)) 'sandbox C: legacy manifest uninstall keeps foreign hook, removes guard'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario E: the user's own settings survive a reinstall: git excludesfile, originals for -RestoreBackups, edits.
$sb = New-Sandbox
try {
    $gitFile = Join-Path $sb '.gitconfig'
    git config --file $gitFile core.excludesfile 'C:\mine\.gitignore'
    $userIgnore = Join-Path $sb '.gitignore_global'
    Set-Content $userIgnore 'MY-ORIGINAL'
    $null = Invoke-Sandboxed $sb 'install.ps1' @()
    $planSkill = Join-Path $sb '.cursor\plugins\local\cursor-prime\skills\plan\SKILL.md'
    Add-Content $planSkill 'my own note'
    $null = Invoke-Sandboxed $sb 'install.ps1' @('-Force')
    $baks = @(Get-ChildItem (Split-Path $planSkill) -Filter '*.bak.*' | ForEach-Object { $_.Name })
    Assert-That (($baks.Count -eq 1) -and ($baks[0] -like 'SKILL.md.bak.*')) "sandbox E: reinstall backs up only the file the user changed (got: $($baks -join ', '))"
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @('-RestoreBackups')
    Assert-That ((git config --file $gitFile --get core.excludesfile 2>$null) -eq 'C:\mine\.gitignore') "sandbox E: uninstall after a reinstall restores the user's core.excludesfile"
    Assert-That ((Get-Content $userIgnore -ErrorAction SilentlyContinue | Select-Object -First 1) -eq 'MY-ORIGINAL') "sandbox E: -RestoreBackups after a reinstall restores the user's original file"
    Assert-That ([string](Get-Content $planSkill -Raw -ErrorAction SilentlyContinue) -match 'my own note') 'sandbox E: -RestoreBackups restores a skill file the user edited after the first install'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario F: upgrading from v0.2.6-v0.3.7, whose guard entry used a different command line.
$sb = New-Sandbox
try {
    $hooksPath = Join-Path $sb '.cursor\hooks.json'
    $oldGuard = Join-Path $sb '.cursor\hooks\guard-destructive.ps1'
    New-Item -ItemType Directory -Force (Split-Path $oldGuard) | Out-Null
    Set-Content $oldGuard 'old guard'
    Set-Content $hooksPath '{"version":1,"hooks":{"beforeShellExecution":[{"command":"./hooks/guard-destructive.ps1"}]}}'
    [pscustomobject]@{
        name = 'cursor-prime'; version = '0.3.7'
        files = @([pscustomobject]@{ path = $hooksPath; backup = $null }, [pscustomobject]@{ path = $oldGuard; backup = $null })
        git_config = [pscustomobject]@{ key = 'core.excludesfile'; set_to = 'x'; previous = $null }
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $sb '.cursor-prime-manifest.json')
    $null = Invoke-Sandboxed $sb 'install.ps1' @('-Force', '-WithHooks')
    Assert-That (((Get-HookCommands $hooksPath) -join ';') -eq $guardHook) 'sandbox F: upgrade replaces the old guard entry instead of adding a second'
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    Assert-That (@(Get-HookCommands $hooksPath | Where-Object { $_ -match 'guard-destructive' }).Count -eq 0) 'sandbox F: uninstall after the upgrade leaves no guard entry'
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

# Scenario G: no Node.js, so npx is missing; install must fail before changing anything.
$sb = New-Sandbox
try {
    Remove-Item (Join-Path $sb '.agents') -Recurse -Force
    $noNode = "$env:SystemRoot\System32;$env:SystemRoot;$env:SystemRoot\System32\WindowsPowerShell\v1.0;" + (Split-Path (Get-Command git).Source)
    $code = Invoke-Sandboxed $sb 'install.ps1' @() $noNode
    $copied = @(Get-ChildItem (Join-Path $sb '.cursor\commands') -Filter '*.md' -ErrorAction SilentlyContinue).Count
    $pluginMade = Test-Path (Join-Path $sb '.cursor\plugins\local\cursor-prime')
    $gitSet = git config --file (Join-Path $sb '.gitconfig') --get core.excludesfile 2>$null
    Assert-That (($code -ne 0) -and ($copied -eq 0) -and -not $pluginMade -and -not $gitSet -and -not (Test-Path (Join-Path $sb '.cursor-prime-manifest.json'))) "sandbox G: install without npx fails before copying or configuring anything (exit $code, copied $copied, plugin $pluginMade, git '$gitSet')"
} finally { Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue }

$afterHash = if (Test-Path $realHooks) { (Get-FileHash $realHooks).Hash } else { 'absent' }
Assert-That ($afterHash -eq $realHooksHash) 'sandbox: real ~/.cursor/hooks.json untouched'
Assert-That ((git config --global --get core.excludesfile 2>$null) -eq $realExcludes) 'sandbox: real git core.excludesfile untouched'

Write-Host ''
if ($script:Failed -gt 0) {
    Write-Host "[cursor-prime] $script:Failed check(s) failed." -ForegroundColor Red
    exit 1
}
Write-Host '[cursor-prime] All checks passed.' -ForegroundColor Green
exit 0
