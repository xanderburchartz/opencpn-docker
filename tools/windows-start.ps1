# Start OpenCPN in Docker on Windows. Run in PowerShell from the project folder:
#   powershell -ExecutionPolicy Bypass -File tools\windows-start.ps1
# The first time it creates .env with the Windows profile, then downloads the image, starts the
# container and opens the browser. Docker Desktop must be running.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host 'Docker not found. Install and start Docker Desktop first.'; exit 1
}
if (-not (Test-Path .env)) {
    (Get-Content .env.example) `
        -replace '^COMPOSE_FILE=docker-compose.yml:docker-compose.mac.yml', '# COMPOSE_FILE=docker-compose.yml:docker-compose.mac.yml' `
        -replace '^# COMPOSE_PATH_SEPARATOR=;', 'COMPOSE_PATH_SEPARATOR=;' `
        -replace '^# COMPOSE_FILE=docker-compose.yml;docker-compose.windows.yml', 'COMPOSE_FILE=docker-compose.yml;docker-compose.windows.yml' |
        Set-Content -Encoding ascii .env
    Write-Host '.env created with the Windows profile.'
}
docker compose up -d
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host 'COM ports on this PC (for tools\serial-to-tcp.py):'
[System.IO.Ports.SerialPort]::GetPortNames() | ForEach-Object { Write-Host "  $_" }
Start-Sleep -Seconds 8
Start-Process 'http://localhost:3080'
