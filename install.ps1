#Requires -Version 5.1
<#
.SYNOPSIS
    Install cursor-prime: a global Cursor settings package.

.DESCRIPTION
    Copies payload originals into the user profile:
      - a local plugin            -> ~/.cursor/plugins/local/cursor-prime/
        (rules that load in every project, and one skill per command whose
        text is generated from payload\commands. The skill is also the slash
        command, so each name appears once)
      - payload\gitignore_global  -> ~/.gitignore_global   (+ git config core.excludesfile)
      - payload\hooks\guard-destructive.ps1 -> ~/.cursor/hooks/ (optional; -WithHooks)
      - payload\hooks\hooks.json entries merged into ~/.cursor/hooks.json, keeping
        other tools' hooks (optional; -WithHooks)

    Also writes ~/.cursor-prime-user-rules.txt, a backup of the rule text. The
    plugin loads the rules. Customize -> Rules -> User lists those plugin rules
    as behavior and maintainability; leave those two. An older rule pasted there
    as free text must be deleted or the rules load twice. After install, run
    Developer: Reload Window and open a new chat. Until that reload, the
    plugin rules are not in effect. A chat already open does not gain them. The wish
    skill is copied from payload\plugin\skills\wish\SKILL.md. It is not
    generated from payload\commands, and it does not rewrite a project.

    If the global security-audit skill is missing, installs it with npx. The skills
    CLI writes that copy to ~/.agents/skills/security-audit (Cursor loads this for
    every local project). ~/.cursor/skills/security-audit/SKILL.md also counts as
    present. The install fails when that command fails. uninstall.ps1 does not
    remove the skill.

    Existing files are backed up to <file>.bak.<timestamp>. A manifest at
    ~/.cursor-prime-manifest.json records what was installed so uninstall.ps1
    can undo precisely, and the clone path (repo) that /submission-init copies
    templates from.

.PARAMETER Force
    Reinstall even if a manifest already exists. Files the previous manifest
    lists that this version no longer ships (e.g. a renamed command) are removed.

.PARAMETER WithHooks
    Install optional user-level hooks (~/.cursor/hooks.json) that ask before
    destructive shell commands. Default: off.

.EXAMPLE
    .\install.ps1

.EXAMPLE
    .\install.ps1 -Force -WithHooks
#>
[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$WithHooks
)

$ErrorActionPreference = 'Stop'

$Repo         = $PSScriptRoot
$HomeDir      = $env:USERPROFILE
$ManifestPath = Join-Path $HomeDir '.cursor-prime-manifest.json'
$Timestamp    = Get-Date -Format 'yyyyMMdd-HHmmss'

function Log  ($m) { Write-Host "[cursor-prime] $m" -ForegroundColor Cyan }
function Warn ($m) { Write-Host "[cursor-prime] $m" -ForegroundColor Yellow }

function Install-FilePair {
    param(
        [string]$SrcRel,
        [string]$DstAbs,
        [ref]$InstalledList,
        $Previous
    )
    $src = Join-Path $Repo $SrcRel
    if (-not (Test-Path $src)) { throw "Source missing: $src" }

    $dstDir = Split-Path $DstAbs -Parent
    if (-not (Test-Path $dstDir)) {
        New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
    }

    # A file an earlier install placed keeps that install's backup, which is the user's original.
    # The copy on disk is backed up again only if the user changed it since.
    $backup = $null
    if ($Previous) { $backup = $Previous.backup }
    if (Test-Path $DstAbs) {
        $onDisk = (Get-FileHash $DstAbs).Hash
        $untouched = $Previous -and ($onDisk -eq $Previous.hash -or $onDisk -eq (Get-FileHash $src).Hash)
        if (-not $untouched) {
            $copy = "$DstAbs.bak.$Timestamp"
            Copy-Item $DstAbs $copy -Force
            Log "Backed up: $DstAbs -> $copy"
            if (-not $backup) { $backup = $copy }
        }
    }

    Copy-Item $src $DstAbs -Force
    Log "Installed: $DstAbs"

    $InstalledList.Value += [pscustomobject]@{ path = $DstAbs; backup = $backup; hash = (Get-FileHash $DstAbs).Hash }
}

function Get-TextHash([string]$Text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash((New-Object Text.UTF8Encoding $false).GetBytes($Text)))).Replace('-', '') }
    finally { $sha.Dispose() }
}

# For files this install generates (the skills), so a reinstall keeps the same backup rules.
function Install-TextFile {
    param([string]$DstAbs, [string]$Text, [ref]$InstalledList, $Previous)

    $dstDir = Split-Path $DstAbs -Parent
    if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Force -Path $dstDir | Out-Null }

    $newHash = Get-TextHash $Text
    $backup = $null
    if ($Previous) { $backup = $Previous.backup }
    if (Test-Path $DstAbs) {
        $onDisk = (Get-FileHash $DstAbs).Hash
        $untouched = $Previous -and ($onDisk -eq $Previous.hash -or $onDisk -eq $newHash)
        if (-not $untouched) {
            $copy = "$DstAbs.bak.$Timestamp"
            Copy-Item $DstAbs $copy -Force
            Log "Backed up: $DstAbs -> $copy"
            if (-not $backup) { $backup = $copy }
        }
    }

    [IO.File]::WriteAllBytes($DstAbs, (New-Object Text.UTF8Encoding $false).GetBytes($Text))
    Log "Installed: $DstAbs"
    $InstalledList.Value += [pscustomobject]@{ path = $DstAbs; backup = $backup; hash = $newHash }
}

$Files = @(
    @{ Src = 'payload\gitignore_global'; Dst = Join-Path $HomeDir '.gitignore_global' }
)

$cmdSrcDir = Join-Path $Repo 'payload\commands'
$commandNames = @(Get-ChildItem -Path $cmdSrcDir -Filter '*.md' -File | ForEach-Object { $_.BaseName })
$PluginRoot = Join-Path $HomeDir '.cursor\plugins\local\cursor-prime'

$Files += @{ Src = 'payload\plugin\.cursor-plugin\plugin.json'; Dst = Join-Path $PluginRoot '.cursor-plugin\plugin.json' }
$Files += @{ Src = 'payload\behavior.mdc';                       Dst = Join-Path $PluginRoot 'rules\behavior.mdc' }
$Files += @{ Src = 'payload\maintainability.mdc';                Dst = Join-Path $PluginRoot 'rules\maintainability.mdc' }
$Files += @{ Src = 'payload\plugin\skills\wish\SKILL.md';        Dst = Join-Path $PluginRoot 'skills\wish\SKILL.md' }

$HooksJsonPath = Join-Path $HomeDir '.cursor\hooks.json'
$HooksDir      = Join-Path $HomeDir '.cursor\hooks'

if ($WithHooks) {
    $Files += @{
        Src = 'payload\hooks\guard-destructive.ps1'
        Dst = Join-Path $HooksDir 'guard-destructive.ps1'
    }
}

# hooks.json is shared with other tools (e.g. rtk), so it is merged entry by entry, never copied over.
function Merge-HookEntries {
    param([string]$HooksPath, [string]$PayloadPath)

    $created = -not (Test-Path $HooksPath)
    $backup  = $null
    $config  = $null
    if (-not $created) {
        $raw = Get-Content $HooksPath -Raw -Encoding UTF8
        if (-not [string]::IsNullOrWhiteSpace($raw)) {
            try { $config = $raw | ConvertFrom-Json }
            catch { throw "$HooksPath is not valid JSON. Fix or move it, then re-run. It was not changed." }
        }
        $backup = "$HooksPath.bak.$Timestamp"
        Copy-Item $HooksPath $backup -Force
        Log "Backed up: $HooksPath -> $backup"
    }
    if (-not $config) { $config = [pscustomobject]@{} }
    if (-not $config.PSObject.Properties['version']) { $config | Add-Member -NotePropertyName version -NotePropertyValue 1 }
    if (-not $config.PSObject.Properties['hooks'] -or $null -eq $config.hooks) {
        $config | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) -Force
    }

    $owned = @()
    $payload = Get-Content $PayloadPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($evt in $payload.hooks.PSObject.Properties) {
        $current = $config.hooks.PSObject.Properties[$evt.Name]
        if ($current -and $null -ne $current.Value -and -not ($current.Value -is [array])) {
            throw "$HooksPath`: hooks.$($evt.Name) is not an array. It was not changed."
        }
        $list = @(if ($current) { $current.Value })
        # An older cursor-prime wrote the guard with a different command line; keeping it would run the guard twice.
        $payloadCommands = @($evt.Value | ForEach-Object { $_.command })
        $list = @($list | Where-Object { $_.command -notmatch 'guard-destructive\.ps1' -or $payloadCommands -contains $_.command })
        foreach ($entry in $evt.Value) {
            if (-not ($list | Where-Object { $_.command -eq $entry.command })) { $list += $entry }
            $owned += [pscustomobject]@{ event = $evt.Name; command = $entry.command }
        }
        $config.hooks | Add-Member -NotePropertyName $evt.Name -NotePropertyValue $list -Force
    }

    $dir = Split-Path $HooksPath -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [IO.File]::WriteAllText($HooksPath, ($config | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
    Log "Merged cursor-prime hook into: $HooksPath"
    return [pscustomobject]@{ path = $HooksPath; backup = $backup; created = $created; entries = $owned }
}

$previousManifest = $null
if (Test-Path $ManifestPath) {
    if (-not $Force) {
        Warn "Already installed (manifest at $ManifestPath)."
        Warn "Run .\uninstall.ps1 first, or use -Force to reinstall."
        exit 1
    }
    try { $previousManifest = Get-Content $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { Warn "Previous manifest unreadable; skipping stale-file cleanup." }
}

foreach ($f in $Files) {
    $src = Join-Path $Repo $f.Src
    if (-not (Test-Path $src)) { throw "Source missing: $src" }
}
$hooksPayload = Join-Path $Repo 'payload\hooks\hooks.json'
if ($WithHooks -and -not (Test-Path $hooksPayload)) { throw "Source missing: $hooksPayload" }

$descriptions = Get-Content (Join-Path $Repo 'payload\plugin\skill-descriptions.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($n in $commandNames) {
    if (-not $descriptions.PSObject.Properties[$n]) { throw "No skill description for /$n. Nothing was changed." }
}
foreach ($p in $descriptions.PSObject.Properties) {
    if ($commandNames -notcontains $p.Name) { throw "Skill description '$($p.Name)' matches no command. Nothing was changed." }
}

# Global skill, every project. Not listed in the manifest: uninstall must not delete it.
# npx skills writes Cursor's global copy under ~/.agents/skills. Cursor also reads ~/.cursor/skills.
# Runs before anything is copied, so a failed npx leaves the machine unchanged.
$securityAuditMarkers = @(
    (Join-Path $HomeDir '.agents\skills\security-audit\SKILL.md'),
    (Join-Path $HomeDir '.cursor\skills\security-audit\SKILL.md')
)
$securityAuditSkill = $securityAuditMarkers | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($securityAuditSkill) {
    Log "Security audit skill already present: $securityAuditSkill"
} else {
    Log "Installing global security audit skill (npx)..."
    if (-not (Get-Command npx -ErrorAction SilentlyContinue)) {
        throw "npx not found. Install Node.js (for npx), then re-run. Nothing was changed."
    }
    & npx --yes skills add https://github.com/cloudflare/security-audit-skill --skill security-audit --global --agent cursor --yes --copy
    if ($LASTEXITCODE -ne 0) {
        throw "Security audit skill install failed (npx exit $LASTEXITCODE). Nothing else was changed."
    }
    $securityAuditSkill = $securityAuditMarkers | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $securityAuditSkill) {
        throw "Security audit skill install finished but marker missing: $($securityAuditMarkers -join ' or ')"
    }
    Log "Installed: $securityAuditSkill"
}

$previousFiles = @{}
if ($previousManifest) { foreach ($old in @($previousManifest.files)) { if ($old) { $previousFiles[$old.path] = $old } } }

$installedFiles = @()

foreach ($f in $Files) {
    Install-FilePair -SrcRel $f.Src -DstAbs $f.Dst -InstalledList ([ref]$installedFiles) -Previous $previousFiles[$f.Dst]
}

foreach ($n in $commandNames) {
    $body = (Get-Content (Join-Path $Repo "payload\commands\$n.md") -Raw -Encoding UTF8).TrimStart([char]0xFEFF).Trim()
    $desc = ([string]$descriptions.$n).Replace('"', '\"')
    $skill = "---`r`nname: $n`r`ndescription: `"$desc`"`r`n---`r`n`r`n$body`r`n"
    Install-TextFile -DstAbs (Join-Path $PluginRoot "skills\$n\SKILL.md") -Text $skill -InstalledList ([ref]$installedFiles) -Previous $previousFiles[(Join-Path $PluginRoot "skills\$n\SKILL.md")]
}

$hooksRecord = $null
if ($WithHooks) {
    $hooksRecord = Merge-HookEntries -HooksPath $HooksJsonPath -PayloadPath $hooksPayload
} elseif ($previousManifest -and $previousManifest.PSObject.Properties['hooks']) {
    $hooksRecord = $previousManifest.hooks
}

$prevExcludes = git config --global --get core.excludesfile 2>$null
if (-not $prevExcludes) { $prevExcludes = $null }
# On a reinstall the current value is our own; the user's value is the one the first install recorded.
if ($previousManifest -and $prevExcludes -eq $previousManifest.git_config.set_to) { $prevExcludes = $previousManifest.git_config.previous }

$gitignoreGlobal = Join-Path $HomeDir '.gitignore_global'
git config --global core.excludesfile $gitignoreGlobal
Log "git config --global core.excludesfile = $gitignoreGlobal"

function Get-MdcBody([string]$Path) {
    $lines = Get-Content $Path -Encoding UTF8
    if ($lines.Count -gt 0 -and $lines[0].Trim() -eq '---') {
        for ($i = 1; $i -lt $lines.Count; $i++) {
            if ($lines[$i].Trim() -eq '---') {
                if ($i + 1 -le $lines.Count - 1) {
                    return ($lines[($i + 1)..($lines.Count - 1)] -join "`r`n").Trim()
                }
                return ''
            }
        }
    }
    return ($lines -join "`r`n").Trim()
}

$behaviorPath = Join-Path $Repo 'payload\behavior.mdc'
$maintPath    = Join-Path $Repo 'payload\maintainability.mdc'
$behaviorBody = Get-MdcBody $behaviorPath
$maintBody    = Get-MdcBody $maintPath
$userRulesText = @"
$behaviorBody

---

$maintBody
"@.Trim()

$userRulesFile = Join-Path $HomeDir '.cursor-prime-user-rules.txt'
Set-Content -Path $userRulesFile -Value $userRulesText -Encoding UTF8
$installedFiles += [pscustomobject]@{ path = $userRulesFile; backup = $null }

# Files the previous install placed that this install no longer ships (e.g. a renamed command).
# Runs after every file above is in $installedFiles, so nothing written by this run counts as stale.
if ($previousManifest) {
    $currentPaths = @($installedFiles | ForEach-Object { $_.path })
    foreach ($old in @($previousManifest.files)) {
        if (-not $old -or $currentPaths -contains $old.path) { continue }
        $isHookFile = ($old.path -eq $HooksJsonPath) -or $old.path.StartsWith("$HooksDir\", [StringComparison]::OrdinalIgnoreCase)
        if ($isHookFile) {
            # Without -WithHooks the old hook stays active; keep it in the manifest so uninstall can still remove it.
            if (-not $WithHooks) { $installedFiles += $old }
            continue
        }
        if (Test-Path $old.path) {
            Remove-Item $old.path -Force
            Log "Removed stale: $($old.path)"
        }
    }
    if (-not $WithHooks -and ($hooksRecord -or ($installedFiles | Where-Object { $_.path -eq $HooksJsonPath }))) {
        Warn "Hooks from a previous install are still active. Run .\uninstall.ps1 to remove them."
    }
}

# Skills are the slash commands now. Drop the command copies an older install placed inside the plugin.
$pluginCommands = Join-Path $PluginRoot 'commands'
if (Test-Path $pluginCommands) { Remove-Item $pluginCommands -Recurse -Force }

$manifest = [pscustomobject]@{
    name         = 'cursor-prime'
    version      = '0.4.3'
    installed_at = (Get-Date).ToString('o')
    repo         = $Repo
    with_hooks   = [bool]$WithHooks
    files        = $installedFiles
    hooks        = $hooksRecord
    git_config   = [pscustomobject]@{
        key      = 'core.excludesfile'
        set_to   = $gitignoreGlobal
        previous = $prevExcludes
    }
}

$manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $ManifestPath -Encoding UTF8
Log "Manifest: $ManifestPath"

Write-Host ""
Log "Installed one skill per command (also the slash command): /plan, /delta, /verify, /iterate, /handoff, /debug, /grill, /submission-init. Plain language triggers the same skill. /wish is the read-only audit."
if ($WithHooks) {
    Log "User hooks installed (~/.cursor/hooks.json). Restart Cursor if hooks do not load immediately."
} else {
    Warn "Hooks not installed (default). Use -WithHooks to add destructive-command guard."
}
Write-Host ""
Warn "Run Developer: Reload Window, then open a new chat."
Warn "This window still has the old plugin list. A chat already open does not gain the rules."
Warn "Customize -> Rules -> User lists the plugin rules as behavior and maintainability. Leave those two."
Warn "If you pasted a cursor-prime User Rule before, delete that free-text paste (Customize -> Rules -> User)."
Warn "The plugin now loads the rules in every project. A pasted copy would load them twice."
Warn "Backup of the rule text: $userRulesFile"
Log "Done."
