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
    Does not judge rule wording.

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
    if ($readme -match '\*\*v(\d+\.\d+\.\d+)\*\* changes that text') { $found['README re-paste line'] = $Matches[1] }
    if ($readme -match '(?m)^### v(\d+\.\d+\.\d+)') { $found['README newest changelog'] = $Matches[1] }
    # Not \b: it would skip "v0.3.8", since "v0" has no word boundary.
    $agentsVersions = [regex]::Matches($agents, '(?<![\d.])\d+\.\d+\.\d+(?![\d.])') | ForEach-Object { $_.Value } | Sort-Object -Unique
    $found['AGENTS.md'] = ($agentsVersions -join ',')

    $expected = $found['install.ps1 manifest']
    if (-not $expected) {
        Fail 'version: no manifest version in install.ps1'
    } elseif ($found.Count -lt 4) {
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
    $installLine = ($install -split "`n" | Where-Object { $_ -match 'Global slash commands installed' }) -join ' '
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

# --- Every command the rules point to exists ---
# The rules are pasted as text, so a .mdc file name in them points at nothing in the user's project.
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
    $cases = @(
        @{ Command = 'git reset --hard'; Expect = 'ask'   },
        @{ Command = 'git status';       Expect = 'allow' }
    )
    foreach ($c in $cases) {
        $stdin = @{ command = $c.Command } | ConvertTo-Json -Compress
        $raw = $stdin | powershell -NoProfile -ExecutionPolicy Bypass -File $guard
        try {
            $got = ($raw | ConvertFrom-Json).permission
            if ($got -eq $c.Expect) { Pass "guard: '$($c.Command)' -> $got" }
            else { Fail "guard: '$($c.Command)' -> $got, expected $($c.Expect)" }
        } catch {
            Fail "guard: '$($c.Command)' output is not JSON: $raw"
        }
    }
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
# install.ps1 still writes the User Rules text to the real clipboard.

function Get-HookCommands([string]$Path) {
    if (-not (Test-Path $Path)) { return @() }
    $config = Get-Content $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    return @(foreach ($evt in $config.hooks.PSObject.Properties) { foreach ($e in $evt.Value) { "$($evt.Name)|$($e.command)" } })
}

function Invoke-Sandboxed([string]$Sandbox, [string]$Script, [string[]]$ScriptArgs) {
    $saved = @{ USERPROFILE = $env:USERPROFILE; HOME = $env:HOME; GIT_CONFIG_GLOBAL = $env:GIT_CONFIG_GLOBAL }
    try {
        $env:USERPROFILE = $Sandbox
        $env:HOME = $Sandbox
        $env:GIT_CONFIG_GLOBAL = Join-Path $Sandbox '.gitconfig'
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
    [pscustomobject]@{
        name = 'cursor-prime'; version = '0.0.0'; files = @([pscustomobject]@{ path = $stale; backup = $null })
        git_config = [pscustomobject]@{ key = 'core.excludesfile'; set_to = 'x'; previous = $null }
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $sb '.cursor-prime-manifest.json')

    $code = Invoke-Sandboxed $sb 'install.ps1' @('-Force', '-WithHooks')
    $cmds = Get-HookCommands $hooksPath
    Assert-That ($code -eq 0) "sandbox A: install -WithHooks exits 0 (got $code)"
    Assert-That (-not (Test-Path $stale)) 'sandbox A: stale command from previous manifest removed'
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
    $null = Invoke-Sandboxed $sb 'uninstall.ps1' @()
    Assert-That (-not (Test-Path $hooksPath)) 'sandbox B: uninstall deletes the hooks.json it created'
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
