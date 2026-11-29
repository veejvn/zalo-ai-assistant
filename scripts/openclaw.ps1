<#
.SYNOPSIS
    Script quan ly OpenClaw Gateway (Phase 1) tren Windows PowerShell.
.EXAMPLE
    .\scripts\openclaw.ps1 up
    .\scripts\openclaw.ps1 probe
    .\scripts\openclaw.ps1 models
    .\scripts\openclaw.ps1 skills
    .\scripts\openclaw.ps1 pairing-list
    .\scripts\openclaw.ps1 pairing-approve -Code ABCD1234
    .\scripts\openclaw.ps1 sync-group-allow
    .\scripts\openclaw.ps1 backup
    .\scripts\openclaw.ps1 restore -BackupFile .\infra\backups\openclaw-state-20261128-210000.tar.gz
#>
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('up', 'down', 'restart', 'status', 'logs', 'probe', 'models', 'skills', 'install-zalo', 'pairing-list', 'pairing-approve', 'sync-group-allow', 'backup', 'restore', 'cli')]
    [string]$Action,

    [string]$Code,

    [string]$BackupFile,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs
)

$ErrorActionPreference = 'Continue'
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$composeArgs = @('--env-file', '.env', '-f', 'infra/docker-compose.yml', '--profile', 'core')
$containerName = 'zalo-ai-openclaw'
$volumeName = 'zalo-ai-assistant_openclaw_state'

function Ensure-OpenClawVolume {
    $null = docker volume inspect $volumeName 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[INFO] Creating external Docker volume '$volumeName'..."
        & docker volume create $volumeName | Out-Null
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
}

Push-Location $repoRoot
try {
    if (-not (Test-Path (Join-Path $repoRoot '.env'))) {
        Write-Error "Khong tim thay tep .env. Hay sao chep tu .env.example va dien key truoc."
    }

    switch ($Action) {
        'up' {
            Ensure-OpenClawVolume
            & docker compose @composeArgs up -d
        }
        'down' {
            & docker compose @composeArgs down
        }
        'restart' {
            & docker compose @composeArgs restart openclaw-gateway
        }
        'status' {
            & docker compose @composeArgs ps
        }
        'logs' {
            & docker compose @composeArgs logs --tail 100 -f openclaw-gateway
        }
        'probe' {
            & docker exec $containerName node dist/index.js channels status --probe
        }
        'models' {
            & docker exec $containerName node dist/index.js models list --provider google
        }
        'skills' {
            & docker exec $containerName node dist/index.js skills list
            if ($LASTEXITCODE -eq 0) {
                & docker exec $containerName node dist/index.js skills check
            }
        }
        'install-zalo' {
            & docker exec $containerName node dist/index.js plugins install npm:@openclaw/zalo
        }
        'pairing-list' {
            & docker exec $containerName node dist/index.js pairing list zalo
        }
        'pairing-approve' {
            if ([string]::IsNullOrWhiteSpace($Code)) {
                Write-Error "Vui long truyen -Code <MA_PAIRING>. Vi du: .\scripts\openclaw.ps1 pairing-approve -Code ABC123"
            }
            & docker exec $containerName node dist/index.js pairing approve zalo $Code
        }
        'sync-group-allow' {
            $rawAllow = ''
            foreach ($line in Get-Content (Join-Path $repoRoot '.env')) {
                if ($line -match '^\s*ZALO_GROUP_ALLOW_FROM\s*=\s*(.*)$') {
                    $rawAllow = $Matches[1].Trim().Trim('"').Trim("'")
                    break
                }
            }
            $ids = @($rawAllow -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('CHANGE_ME') })
            $jsonArr = if ($ids.Count -eq 0) { '[]' } else { '[' + (($ids | ForEach-Object { '"' + ($_ -replace '"', '\"') + '"' }) -join ',') + ']' }
            $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($jsonArr))
            & docker exec $containerName sh -c "node dist/index.js config set --strict-json --replace channels.zalo.accounts.default.groupAllowFrom `$(echo $b64 | base64 -d)"
            if ($LASTEXITCODE -eq 0) {
                Write-Host "[PASS] Synced $($ids.Count) Zalo user ID(s) from .env to groupAllowFrom." -ForegroundColor Green
            }
        }
        'backup' {
            Ensure-OpenClawVolume
            $backupDir = Join-Path $repoRoot 'infra\backups'
            New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $archiveName = "openclaw-state-$stamp.tar.gz"
            $archiveFull = Join-Path $backupDir $archiveName

            $wasRunning = (docker inspect --format '{{.State.Running}}' $containerName 2>$null) -eq 'true'
            if ($wasRunning) {
                Write-Host "[INFO] Stopping $containerName gracefully before backup..."
                & docker compose @composeArgs stop openclaw-gateway
            }
            try {
                Write-Host "[INFO] Exporting Docker volume '$volumeName' to infra\backups\$archiveName ..."
                & docker run --rm -v "${volumeName}:/src:ro" -v "${backupDir}:/dst" alpine sh -c "tar -czf /dst/$archiveName -C /src ."
                if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
                Write-Host "[PASS] Backup created: infra\backups\$archiveName" -ForegroundColor Green
            }
            finally {
                if ($wasRunning) {
                    Write-Host "[INFO] Restarting $containerName..."
                    & docker compose @composeArgs start openclaw-gateway
                }
            }
        }
        'restore' {
            if ([string]::IsNullOrWhiteSpace($BackupFile)) {
                Write-Error "Vui long truyen -BackupFile <duong_dan_file_tar_gz>."
            }
            $resolvedBackup = Resolve-Path $BackupFile -ErrorAction Stop
            $backupParent = Split-Path -Path $resolvedBackup.Path -Parent
            $backupName = Split-Path -Path $resolvedBackup.Path -Leaf

            $isRunning = (docker inspect --format '{{.State.Running}}' $containerName 2>$null) -eq 'true'
            if ($isRunning) {
                Write-Host "[INFO] Stopping $containerName before restore..."
                & docker compose @composeArgs stop openclaw-gateway
            }
            Ensure-OpenClawVolume
            Write-Host "[INFO] Restoring '$backupName' into volume '$volumeName'..."
            & docker run --rm -v "${volumeName}:/dst" -v "${backupParent}:/src:ro" alpine sh -c "rm -rf /dst/* /dst/.[!.]* /dst/..?* 2>/dev/null || true; tar -xzf /src/$backupName -C /dst"
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
            Write-Host "[PASS] Restore complete. Run '.\scripts\openclaw.ps1 up' to start OpenClaw." -ForegroundColor Green
        }
        'cli' {
            if (-not $ExtraArgs -or $ExtraArgs.Count -eq 0) {
                & docker exec $containerName node dist/index.js --help
            } else {
                & docker exec $containerName node dist/index.js @ExtraArgs
            }
        }
    }
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
