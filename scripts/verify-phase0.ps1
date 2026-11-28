<#
.SYNOPSIS
    Kiểm tra điều kiện sẵn sàng Phase 0 (Project Foundation) cho Zalo AI Assistant.
.DESCRIPTION
    Script chỉ đọc (read-only), KHÔNG in giá trị API key/token ra màn hình.
    Dùng cờ -SkipNetwork nếu chưa cần kiểm tra kết nối mạng tới Gemini API.
#>
param(
    [switch]$SkipNetwork
)

$ErrorActionPreference = 'Stop'

$script:PassCount = 0
$script:WarnCount = 0
$script:FailCount = 0

function Write-Result {
    param(
        [ValidateSet('PASS', 'WARN', 'FAIL', 'INFO')]
        [string]$Status,
        [string]$Message
    )
    switch ($Status) {
        'PASS' { $script:PassCount++; Write-Host "[PASS] $Message" -ForegroundColor Green }
        'WARN' { $script:WarnCount++; Write-Host "[WARN] $Message" -ForegroundColor Yellow }
        'FAIL' { $script:FailCount++; Write-Host "[FAIL] $Message" -ForegroundColor Red }
        'INFO' { Write-Host "[INFO] $Message" -ForegroundColor Cyan }
    }
}

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
Push-Location $repoRoot

try {
    Write-Host "=== Kiem tra Phase 0: Zalo AI Assistant ===" -ForegroundColor White
    Write-Host "Thu muc du an: $repoRoot`n"

    # 1. Kiểm tra cấu trúc tệp & thư mục Phase 0
    $requiredPaths = @(
        '.gitignore',
        '.gitattributes',
        '.env.example',
        'README.md',
        'MEMORY_BANK.md',
        'docs\README.md',
        'openclaw\README.md',
        'openclaw\workspace\skills\.gitkeep',
        'apps\zalo-oa-adapter\README.md',
        'infra\README.md',
        'infra\wsl\wslconfig.example',
        'infra\n8n\README.md'
    )

    $missingFiles = @()
    foreach ($relPath in $requiredPaths) {
        if (-not (Test-Path (Join-Path $repoRoot $relPath))) {
            $missingFiles += $relPath
        }
    }

    if ($missingFiles.Count -eq 0) {
        Write-Result -Status 'PASS' -Message "Du 12 tep/cau truc thu muc Phase 0 (va tai lieu docs/)."
    } else {
        Write-Result -Status 'FAIL' -Message "Thieu tep Phase 0: $($missingFiles -join ', ')"
    }

    # 2. Kiểm tra Git và quy tắc .gitignore bảo vệ secrets
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $gitVer = (git --version 2>$null)
        Write-Result -Status 'PASS' -Message "Git san sang ($gitVer)."
        $null = git check-ignore -q .env 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Result -Status 'PASS' -Message ".gitignore da chan dung tep .env."
        } else {
            Write-Result -Status 'FAIL' -Message ".gitignore KHONG chan tep .env!"
        }
    } else {
        Write-Result -Status 'FAIL' -Message "Chua cai dat Git."
    }

    # 3. Kiểm tra Node.js & npm
    if (Get-Command node -ErrorAction SilentlyContinue) {
        $nodeVer = (node --version 2>$null)
        $npmVer = (npm --version 2>$null)
        Write-Result -Status 'PASS' -Message "Node.js ($nodeVer) & npm ($npmVer) san sang."
    } else {
        Write-Result -Status 'WARN' -Message "Chua tim thay Node.js (se can o Phase 3 cho NestJS)."
    }

    # 4. Kiểm tra WSL2 và .wslconfig
    if (Get-Command wsl -ErrorAction SilentlyContinue) {
        $wslRaw = (& wsl -l -q 2>$null | Out-String)
        $distros = $wslRaw -replace "`0", "" -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }
        $linuxDistros = $distros | Where-Object { $_ -notin @('docker-desktop', 'docker-desktop-data') }
        if ($linuxDistros.Count -gt 0) {
            Write-Result -Status 'PASS' -Message "WSL2 da co distro Linux: $($linuxDistros -join ', ')."
        } else {
            Write-Result -Status 'WARN' -Message "WSL2 chua co distro Linux (nhu Ubuntu). Khuyen nghi chay: wsl --install -d Ubuntu"
        }
    } else {
        Write-Result -Status 'WARN' -Message "Khong tim thay lenh wsl."
    }

    $wslConfigPath = Join-Path $env:USERPROFILE '.wslconfig'
    if (Test-Path $wslConfigPath) {
        Write-Result -Status 'PASS' -Message "Da co tep $wslConfigPath."
    } else {
        Write-Result -Status 'WARN' -Message "Chua co $wslConfigPath. Sao chep tu infra\wsl\wslconfig.example de gioi han RAM WSL2."
    }

    # 5. Kiểm tra Docker CLI, Compose và Docker Daemon
    if (Get-Command docker -ErrorAction SilentlyContinue) {
        $dockerVer = (docker --version 2>$null)
        $composeVer = (docker compose version 2>$null)
        Write-Result -Status 'PASS' -Message "Docker CLI ($dockerVer) & $composeVer."

        $dockerInfoErr = $null
        try {
            $serverVer = docker info --format '{{.ServerVersion}}' 2>&1
            if ($LASTEXITCODE -eq 0 -and $serverVer) {
                Write-Result -Status 'PASS' -Message "Docker Daemon dang chay (Server $serverVer)."
            } else {
                Write-Result -Status 'WARN' -Message "Docker Daemon chua chay. Hay mo ung dung Docker Desktop truoc Phase 1."
            }
        } catch {
            Write-Result -Status 'WARN' -Message "Docker Daemon chua ket noi duoc. Hay mo Docker Desktop truoc Phase 1."
        }
    } else {
        Write-Result -Status 'FAIL' -Message "Chua cai dat Docker CLI."
    }

    # 6. Kiểm tra .env và API Keys (an toàn, không in giá trị secret)
    $envPath = Join-Path $repoRoot '.env'
    $envMap = @{}
    if (-not (Test-Path $envPath)) {
        Write-Result -Status 'WARN' -Message "Chua co tep .env. Hay chay: Copy-Item .env.example .env va dien GEMINI_API_KEY + ZALO_BOT_TOKEN."
    } else {
        Write-Result -Status 'PASS' -Message "Da ton tai tep .env."
        foreach ($line in Get-Content $envPath) {
            $trimmed = $line.Trim()
            if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
            $idx = $trimmed.IndexOf('=')
            if ($idx -gt 0) {
                $k = $trimmed.Substring(0, $idx).Trim()
                $v = $trimmed.Substring($idx + 1).Trim().Trim('"').Trim("'")
                $envMap[$k] = $v
            }
        }

        $geminiKey = $envMap['GEMINI_API_KEY']
        if ([string]::IsNullOrWhiteSpace($geminiKey) -or $geminiKey.StartsWith('CHANGE_ME')) {
            Write-Result -Status 'WARN' -Message "GEMINI_API_KEY trong .env chua duoc dien gia tri that."
        } elseif ($SkipNetwork) {
            Write-Result -Status 'INFO' -Message "Da cau hinh GEMINI_API_KEY (bo qua test mang vi co -SkipNetwork)."
        } else {
            try {
                $resp = Invoke-RestMethod -Uri 'https://generativelanguage.googleapis.com/v1beta/models?pageSize=5' `
                    -Headers @{ 'x-goog-api-key' = $geminiKey } -Method Get -TimeoutSec 10
                $sampleNames = @($resp.models | Select-Object -First 3 | ForEach-Object { $_.name }) -join ', '
                Write-Result -Status 'PASS' -Message "Ket noi Gemini API thanh cong (models.list vi du: $sampleNames)."
            } catch {
                $statusCode = $null
                if ($_.Exception.Response) {
                    $statusCode = [int]$_.Exception.Response.StatusCode
                }
                Write-Result -Status 'FAIL' -Message "Ket noi Gemini API that bai (HTTP Status: $statusCode). Kiem tra lai GEMINI_API_KEY hoac mang."
            }
        }

        $zaloToken = $envMap['ZALO_BOT_TOKEN']
        if ([string]::IsNullOrWhiteSpace($zaloToken) -or $zaloToken.StartsWith('CHANGE_ME')) {
            Write-Result -Status 'WARN' -Message "ZALO_BOT_TOKEN trong .env chua duoc dien gia tri that."
        } elseif ($zaloToken -match '^\d+:.+$') {
            Write-Result -Status 'PASS' -Message "ZALO_BOT_TOKEN dung dinh dang numeric_id:secret (se probe truc tiep qua OpenClaw o Phase 1)."
        } else {
            Write-Result -Status 'WARN' -Message "ZALO_BOT_TOKEN khong khop dinh dang chuan numeric_id:secret."
        }
    }

    Write-Host "`n=== Tong ket: PASS=$($script:PassCount) | WARN=$($script:WarnCount) | FAIL=$($script:FailCount) ===" -ForegroundColor White
    if ($script:FailCount -gt 0) {
        exit 1
    }
    exit 0
}
finally {
    Pop-Location
}
