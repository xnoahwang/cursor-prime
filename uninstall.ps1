#Requires -Version 5.1
<#
.SYNOPSIS
    Uninstall cursor-prime.

.DESCRIPTION
    Reads ~/.cursor-prime-manifest.json (written by install.ps1) and removes
    the files it installed (global commands, User Rules backup text, the
    global gitignore, and the ~/.cursor/rules/behavior.mdc copy that
    versions before 0.3.10 placed). Restores the
    previous git core.excludesfile value, or unsets it if there was none.
    Backups created at install time are NOT touched unless -RestoreBackups
    is passed.

    ~/.cursor/hooks.json is never deleted wholesale: only cursor-prime's
    entries are removed, and the file is deleted only if cursor-prime created
    it and nothing else is left. Its backup is never restored.

    Does not clear Customize -> Rules -> User (no file API). After uninstall
    the plugin rules behavior and maintainability leave that list. Remove a
    leftover free-text paste manually if you want a full reset. Removes the
    local plugin directory once its files are gone.

    Does not remove the Cloudflare security-audit skill. Uninstall leaves
    ~/.agents/skills/security-audit/ in place (it is not listed in the manifest).

.PARAMETER RestoreBackups
    For each removed file, if a .bak.<timestamp> exists from install,
    rename it back into place.

.EXAMPLE
    .\uninstall.ps1

.EXAMPLE
    .\uninstall.ps1 -RestoreBackups
#>
[CmdletBinding()]
param(
    [switch]$RestoreBackups
)

$ErrorActionPreference = 'Stop'

$HomeDir      = $env:USERPROFILE
$ManifestPath = Join-Path $HomeDir '.cursor-prime-manifest.json'

function Log  ($m) { Write-Host "[cursor-prime] $m" -ForegroundColor Cyan }
function Warn ($m) { Write-Host "[cursor-prime] $m" -ForegroundColor Yellow }

if (-not (Test-Path $ManifestPath)) {
    Warn "Not installed (no manifest at $ManifestPath)."
    exit 0
}

$manifest = Get-Content $ManifestPath -Raw | ConvertFrom-Json
$HooksJsonPath = Join-Path $HomeDir '.cursor\hooks.json'

# hooks.json may hold other tools' hooks (e.g. rtk): remove only cursor-prime's entries.
# Entries = null means a pre-merge manifest; match the guard script by name instead.
function Remove-HookEntries {
    param([string]$HooksPath, $Entries, [bool]$Created)

    if (-not (Test-Path $HooksPath)) { return }
    try { $config = Get-Content $HooksPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { Warn "$HooksPath is not valid JSON; left unchanged. Remove the cursor-prime hook by hand."; return }
    if (-not $config -or -not $config.PSObject.Properties['hooks'] -or $null -eq $config.hooks) { return }

    foreach ($evt in @($config.hooks.PSObject.Properties)) {
        $keep = @($evt.Value | Where-Object {
            $command = $_.command
            if ($null -eq $Entries) { $command -notmatch 'guard-destructive\.ps1' }
            else { -not ($Entries | Where-Object { $_.event -eq $evt.Name -and $_.command -eq $command }) }
        })
        if ($keep.Count -eq 0) { $config.hooks.PSObject.Properties.Remove($evt.Name) }
        else { $config.hooks | Add-Member -NotePropertyName $evt.Name -NotePropertyValue $keep -Force }
    }

    if ($Created -and @($config.hooks.PSObject.Properties).Count -eq 0) {
        Remove-Item $HooksPath -Force
        Log "Removed: $HooksPath"
    } else {
        [IO.File]::WriteAllText($HooksPath, ($config | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
        Log "Removed cursor-prime hook from: $HooksPath"
    }
}

foreach ($f in $manifest.files) {
    if ($f.path -eq $HooksJsonPath) {
        Remove-HookEntries -HooksPath $f.path -Entries $null -Created ($null -eq $f.backup)
        if ($f.backup -and (Test-Path $f.backup)) { Log "Backup kept (not restored; other hooks may have changed since): $($f.backup)" }
        continue
    }

    if (Test-Path $f.path) {
        Remove-Item $f.path -Force
        Log "Removed: $($f.path)"
    }

    if ($f.backup -and (Test-Path $f.backup)) {
        if ($RestoreBackups) {
            Move-Item $f.backup $f.path -Force
            Log "Restored: $($f.path)  (from $($f.backup))"
        } else {
            Log "Backup kept: $($f.backup)"
        }
    }
}

if ($manifest.PSObject.Properties['hooks'] -and $manifest.hooks) {
    $entries = if ($null -eq $manifest.hooks.entries) { $null } else { @($manifest.hooks.entries) }
    Remove-HookEntries -HooksPath $manifest.hooks.path -Entries $entries -Created ([bool]$manifest.hooks.created)
    if ($manifest.hooks.backup -and (Test-Path $manifest.hooks.backup)) {
        Log "Backup kept (not restored; other hooks may have changed since): $($manifest.hooks.backup)"
    }
}

$key      = $manifest.git_config.key
$ourValue = $manifest.git_config.set_to
$prevVal  = $manifest.git_config.previous

$current = git config --global --get $key 2>$null
if (-not $current) { $current = $null }

if ($current -eq $ourValue) {
    if ($prevVal -and $prevVal -ne $ourValue) {
        git config --global $key $prevVal
        Log "Restored git $key = $prevVal"
    } else {
        git config --global --unset $key 2>$null | Out-Null
        Log "Unset git $key"
    }
}

Remove-Item $ManifestPath

$pluginRoot = Join-Path $HomeDir '.cursor\plugins\local\cursor-prime'
if ((Test-Path $pluginRoot) -and -not (Get-ChildItem $pluginRoot -Recurse -File -Force -ErrorAction SilentlyContinue)) {
    Remove-Item $pluginRoot -Recurse -Force
    Log "Removed: $pluginRoot"
}
Log "Uninstalled."
