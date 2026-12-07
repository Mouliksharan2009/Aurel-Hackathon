$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$python = Join-Path $PSScriptRoot ".venv\Scripts\python.exe"

if (!(Test-Path $python)) {
    throw "Backend virtual environment missing. Run: uv venv backend\.venv; uv pip install --python backend\.venv\Scripts\python.exe -r backend\requirements.txt"
}

Write-Host "Starting AUREL backend on http://0.0.0.0:8000 ..."
Start-Process -FilePath $python -ArgumentList @(
    "-m", "uvicorn", "main:app",
    "--app-dir", $PSScriptRoot,
    "--host", "0.0.0.0",
    "--port", "8000"
) -WorkingDirectory $root

Start-Sleep -Seconds 2
Write-Host "Starting LiveKit agent ..."
Start-Process -FilePath $python -ArgumentList @(
    (Join-Path $PSScriptRoot "agent.py"), "dev"
) -WorkingDirectory $root

Start-Sleep -Seconds 1
Write-Host "Starting LiveKit interpreter agent ..."
Start-Process -FilePath $python -ArgumentList @(
    (Join-Path $PSScriptRoot "translation_agent.py"), "dev"
) -WorkingDirectory $root

Write-Host "Backend and agents started. Keep the windows/processes running."
