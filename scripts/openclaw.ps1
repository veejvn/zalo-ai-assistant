<#
.SYNOPSIS
    Script quan ly OpenClaw Gateway, PostgreSQL va n8n Automation tren Windows PowerShell.
.EXAMPLE
    .\scripts\openclaw.ps1 up
    .\scripts\openclaw.ps1 automation-up
    .\scripts\openclaw.ps1 automation-status
    .\scripts\openclaw.ps1 test-hooks
    .\scripts\openclaw.ps1 mcp-connect-n8n
    .\scripts\openclaw.ps1 probe
    .\scripts\openclaw.ps1 models
    .\scripts\openclaw.ps1 skills
    .\scripts\openclaw.ps1 pairing-list
    .\scripts\openclaw.ps1 pairing-approve -Code ABCD1234
    .\scripts\openclaw.ps1 sync-group-allow
    .\scripts\openclaw.ps1 backup
    .\scripts\openclaw.ps1 backup-all
    .\scripts\openclaw.ps1 restore -BackupFile .\infra\backups\openclaw-state-20261128-210000.tar.gz
#>
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet(
        'up', 'down', 'restart', 'status', 'logs',
        'automation-up', 'automation-down', 'automation-status', 'automation-logs', 'test-hooks', 'mcp-connect-n8n',
        'probe', 'models', 'skills', 'install-zalo',
        'pairing-list', 'pairing-approve', 'sync-group-allow',
        'backup', 'backup-all', 'restore', 'cli'
    )]
    [string]$Action,

    [string]$Code,

    [string]$BackupFile,

    [string]$McpUrl = 'http://n8n:5678/mcp/zalo-assistant-tools',

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs
)

$ErrorActionPreference = 'Continue'
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$composeCoreArgs = @('--env-file', '.env', '-f', 'infra/docker-compose.yml', '--profile', 'core')
$composeAllArgs = @('--env-file', '.env', '-f', 'infra/docker-compose.yml', '--profile', 'core', '--profile', 'automation')
$containerName = 'zalo-ai-openclaw'
$pgContainerName = 'zalo-ai-postgres'
$n8nContainerName = 'zalo-ai-n8n'
$volumeName = 'zalo-ai-assistant_openclaw_state'
$pgVolumeName = 'zalo-ai-assistant_pg_data'
$n8nVolumeName = 'zalo-ai-assistant_n8n_data'

function Ensure-DockerVolume {
    param([Parameter(Mandatory = $true)][string]$Name)
    $null = docker volume inspect $Name 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[INFO] Creating external Docker volume '$Name'..."
        & docker volume create $Name | Out-Null
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
}

function Get-DotEnvValue {
    param(
        [Parameter(Mandatory = $true)][string]$Key,
        [string]$Default = ''
    )
    $envFile = Join-Path $repoRoot '.env'
    foreach ($line in Get-Content -Path $envFile -Encoding UTF8) {
        if ($line -match "^\s*$([regex]::Escape($Key))\s*=\s*(.*)$") {
            return $Matches[1].Trim().Trim('"').Trim("'")
        }
    }
    return $Default
}

function Invoke-HttpStatus {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [string]$Method = 'POST',
        [hashtable]$Headers = @{},
        [string]$Body = '{}'
    )
    try {
        $resp = Invoke-WebRequest -Uri $Uri -Method $Method -Headers $Headers -ContentType 'application/json' -Body $Body -UseBasicParsing -TimeoutSec 20
        return [int]$resp.StatusCode
    }
    catch {
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
            return [int]$_.Exception.Response.StatusCode
        }
        throw
    }
}

Push-Location $repoRoot
try {
    if (-not (Test-Path (Join-Path $repoRoot '.env'))) {
        Write-Error "Khong tim thay tep .env. Hay sao chep tu .env.example va dien key truoc."
    }

    switch ($Action) {
        'up' {
            Ensure-DockerVolume -Name $volumeName
            & docker compose @composeCoreArgs up -d
        }
        'down' {
            & docker compose @composeCoreArgs down
        }
        'restart' {
            & docker compose @composeCoreArgs restart openclaw-gateway
        }
        'status' {
            & docker compose @composeCoreArgs ps
        }
        'logs' {
            & docker compose @composeCoreArgs logs --tail 100 -f openclaw-gateway
        }
        'automation-up' {
            Ensure-DockerVolume -Name $volumeName
            Ensure-DockerVolume -Name $pgVolumeName
            Ensure-DockerVolume -Name $n8nVolumeName
            & docker compose @composeAllArgs up -d
        }
        'automation-down' {
            & docker compose @composeAllArgs down
        }
        'automation-status' {
            & docker compose @composeAllArgs ps
        }
        'automation-logs' {
            if ($ExtraArgs -and $ExtraArgs.Count -gt 0) {
                & docker compose @composeAllArgs logs --tail 100 -f @ExtraArgs
            } else {
                & docker compose @composeAllArgs logs --tail 100 -f n8n
            }
        }
        'test-hooks' {
            $hooksToken = Get-DotEnvValue -Key 'OPENCLAW_HOOKS_TOKEN'
            $openclawPort = Get-DotEnvValue -Key 'OPENCLAW_PORT' -Default '18789'
            if ([string]::IsNullOrWhiteSpace($hooksToken) -or $hooksToken.StartsWith('CHANGE_ME')) {
                Write-Error "OPENCLAW_HOOKS_TOKEN chua duoc cau hinh hop le trong .env."
            }
            $baseUrl = "http://127.0.0.1:${openclawPort}/hooks/agent"
            $payload = '{"message":"Phase 3 hooks auth smoke check","name":"n8n-smoke-test","agentId":"main","deliver":false}'
            $failed = 0

            $c1 = Invoke-HttpStatus -Uri $baseUrl -Body $payload
            if ($c1 -eq 401) {
                Write-Host "[PASS] Hooks missing token -> HTTP $c1" -ForegroundColor Green
            } else {
                Write-Host "[FAIL] Hooks missing token -> HTTP $c1 (expected 401)" -ForegroundColor Red
                $failed++
            }

            $c2 = Invoke-HttpStatus -Uri $baseUrl -Headers @{ Authorization = 'Bearer invalid-hooks-token-for-test' } -Body $payload
            if ($c2 -eq 401) {
                Write-Host "[PASS] Hooks wrong token -> HTTP $c2" -ForegroundColor Green
            } else {
                Write-Host "[FAIL] Hooks wrong token -> HTTP $c2 (expected 401)" -ForegroundColor Red
                $failed++
            }

            $c3 = Invoke-HttpStatus -Uri "${baseUrl}?token=${hooksToken}" -Body $payload
            if ($c3 -eq 400 -or $c3 -eq 401) {
                Write-Host "[PASS] Hooks query-string token rejected -> HTTP $c3" -ForegroundColor Green
            } else {
                Write-Host "[FAIL] Hooks query-string token -> HTTP $c3 (expected 400 or 401)" -ForegroundColor Red
                $failed++
            }

            $c4 = Invoke-HttpStatus -Uri $baseUrl -Headers @{ Authorization = "Bearer $hooksToken" } -Body $payload
            if ($c4 -eq 200 -or $c4 -eq 202) {
                Write-Host "[PASS] Hooks valid Bearer token -> HTTP $c4" -ForegroundColor Green
            } else {
                Write-Host "[FAIL] Hooks valid Bearer token -> HTTP $c4 (expected 200 or 202)" -ForegroundColor Red
                $failed++
            }

            if ($failed -gt 0) { exit 1 }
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
            $rawAllow = Get-DotEnvValue -Key 'ZALO_GROUP_ALLOW_FROM'
            $ids = @($rawAllow -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('CHANGE_ME') })
            $jsonArr = if ($ids.Count -eq 0) { '[]' } else { '[' + (($ids | ForEach-Object { '"' + ($_ -replace '"', '\"') + '"' }) -join ',') + ']' }
            $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($jsonArr))
            & docker exec $containerName sh -c "node dist/index.js config set --strict-json --replace channels.zalo.accounts.default.groupAllowFrom `$(echo $b64 | base64 -d)"
            if ($LASTEXITCODE -eq 0) {
                Write-Host "[PASS] Synced $($ids.Count) Zalo user ID(s) from .env to groupAllowFrom." -ForegroundColor Green
            }
        }
        'backup' {
            Ensure-DockerVolume -Name $volumeName
            $backupDir = Join-Path $repoRoot 'infra\backups'
            New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $archiveName = "openclaw-state-$stamp.tar.gz"

            $wasRunning = (docker inspect --format '{{.State.Running}}' $containerName 2>$null) -eq 'true'
            if ($wasRunning) {
                Write-Host "[INFO] Stopping $containerName gracefully before backup..."
                & docker compose @composeCoreArgs stop openclaw-gateway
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
                    & docker compose @composeCoreArgs start openclaw-gateway
                }
            }
        }
        'backup-all' {
            Ensure-DockerVolume -Name $volumeName
            Ensure-DockerVolume -Name $pgVolumeName
            Ensure-DockerVolume -Name $n8nVolumeName
            $backupDir = Join-Path $repoRoot 'infra\backups'
            New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

            # 1. OpenClaw state
            $openclawArchive = "openclaw-state-$stamp.tar.gz"
            $openclawRunning = (docker inspect --format '{{.State.Running}}' $containerName 2>$null) -eq 'true'
            if ($openclawRunning) {
                Write-Host "[INFO] Stopping $containerName gracefully before backup..."
                & docker compose @composeAllArgs stop openclaw-gateway
            }
            try {
                Write-Host "[INFO] Exporting '$volumeName' -> infra\backups\$openclawArchive ..."
                & docker run --rm -v "${volumeName}:/src:ro" -v "${backupDir}:/dst" alpine sh -c "tar -czf /dst/$openclawArchive -C /src ."
                if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
                Write-Host "[PASS] OpenClaw backup: infra\backups\$openclawArchive" -ForegroundColor Green
            }
            finally {
                if ($openclawRunning) {
                    & docker compose @composeAllArgs start openclaw-gateway
                }
            }

            # 2. PostgreSQL pg_dump (if running)
            $pgRunning = (docker inspect --format '{{.State.Running}}' $pgContainerName 2>$null) -eq 'true'
            if ($pgRunning) {
                $pgUser = Get-DotEnvValue -Key 'POSTGRES_USER' -Default 'zalo_ai'
                $pgDb = Get-DotEnvValue -Key 'POSTGRES_DB' -Default 'zalo_ai_assistant'
                $pgDumpName = "postgres-$stamp.sql.gz"
                $pgDumpFull = Join-Path $backupDir $pgDumpName
                Write-Host "[INFO] Running pg_dump on '$pgContainerName' -> infra\backups\$pgDumpName ..."
                & docker exec $pgContainerName sh -c "pg_dump -U `"$pgUser`" -d `"$pgDb`" | gzip -c > /tmp/$pgDumpName"
                if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
                & docker cp "${pgContainerName}:/tmp/$pgDumpName" $pgDumpFull
                $cpExit = $LASTEXITCODE
                & docker exec $pgContainerName rm -f "/tmp/$pgDumpName" 2>$null | Out-Null
                if ($cpExit -ne 0) { exit $cpExit }
                Write-Host "[PASS] PostgreSQL backup: infra\backups\$pgDumpName" -ForegroundColor Green
            } else {
                Write-Host "[WARN] $pgContainerName is not running; skipped pg_dump." -ForegroundColor Yellow
            }

            # 3. n8n data volume
            $n8nArchive = "n8n-data-$stamp.tar.gz"
            $n8nRunning = (docker inspect --format '{{.State.Running}}' $n8nContainerName 2>$null) -eq 'true'
            if ($n8nRunning) {
                Write-Host "[INFO] Stopping $n8nContainerName gracefully before backup..."
                & docker compose @composeAllArgs stop n8n
            }
            try {
                Write-Host "[INFO] Exporting '$n8nVolumeName' -> infra\backups\$n8nArchive ..."
                & docker run --rm -v "${n8nVolumeName}:/src:ro" -v "${backupDir}:/dst" alpine sh -c "tar -czf /dst/$n8nArchive -C /src ."
                if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
                Write-Host "[PASS] n8n backup: infra\backups\$n8nArchive" -ForegroundColor Green
            }
            finally {
                if ($n8nRunning) {
                    & docker compose @composeAllArgs start n8n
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
                & docker compose @composeCoreArgs stop openclaw-gateway
            }
            Ensure-DockerVolume -Name $volumeName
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
        'mcp-connect-n8n' {
            $mcpObj = @{
                url       = $McpUrl
                transport = 'streamable-http'
                headers   = @{
                    Authorization = 'Bearer ${N8N_WEBHOOK_SECRET}'
                }
            }
            $mcpJson = $mcpObj | ConvertTo-Json -Compress -Depth 4
            $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($mcpJson))
            $nodeScript = @"
const { execFileSync } = require('child_process');
const cfg = Buffer.from('$b64', 'base64').toString('utf8');
execFileSync('node', ['dist/index.js', 'mcp', 'set', 'n8n', cfg], { stdio: 'inherit' });
"@
            $nodeScript | & docker exec -i $containerName node -
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
            & docker exec $containerName node dist/index.js mcp reload
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
            & docker exec $containerName node dist/index.js mcp status
        }
    }
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
