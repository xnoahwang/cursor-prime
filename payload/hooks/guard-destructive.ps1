#Requires -Version 5.1
# cursor-prime: optional destructive-shell guard (fail open on error)
$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    if (-not $raw) {
        Write-Output '{"permission":"allow"}'
        exit 0
    }

    $payload = $raw | ConvertFrom-Json
    $command = [string]$payload.command

    # Flags are matched in any order: agents write "-Force -Recurse" as often as "-Recurse -Force".
    $patterns = @(
        'git\s+reset\s+--hard',
        'git\s+push\b.*\s(--force|-f\b)',
        'git\s+clean\b.*\s-[a-z]*f',
        'git\s+checkout\b.*\s--\s+\.',
        'git\s+restore\b(?!.*--staged)',
        '(?-i)git\s+branch\b.*\s-D\b',
        'git\s+stash\s+(drop|clear)\b',
        '\b(Remove-Item|ri|rm|rmdir|rd|del|erase)\b(?=.*\s-(r|rec\w*|[fr]{2,})\b)(?=.*\s-(f|fo\w*|[fr]{2,})\b)',
        '\b(rmdir|rd)\b.*\s/s\b',
        '\b(del|erase)\b.*\s/s\b',
        'format\s+[a-zA-Z]:',
        'diskpart'
    )

    foreach ($p in $patterns) {
        if ($command -match $p) {
            $msg = 'This shell command may be destructive or irreversible. Review before continuing.'
            Write-Output (@{
                permission    = 'ask'
                user_message  = $msg
                agent_message = 'cursor-prime hook flagged a potentially destructive shell command.'
            } | ConvertTo-Json -Compress)
            exit 0
        }
    }

    Write-Output '{"permission":"allow"}'
    exit 0
}
catch {
    Write-Output '{"permission":"allow"}'
    exit 0
}
