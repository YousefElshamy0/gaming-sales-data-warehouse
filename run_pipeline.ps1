# run_pipeline.ps1
# Windows shortcut for:  python run_pipeline.py
# (run_pipeline.py does the real work and also runs on macOS / Linux)
#
# Usage:  powershell -ExecutionPolicy Bypass -File .\run_pipeline.ps1

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

function Test-Python($exe) {
    try { $v = & $exe --version 2>&1; return ($LASTEXITCODE -eq 0 -and "$v" -match "Python 3") } catch { return $false }
}
$python = $env:PYTHON_EXE
if (-not $python) {
    foreach ($candidate in "python", "py", "python3") {
        if (Test-Python $candidate) { $python = $candidate; break }
    }
    if (-not $python) { throw "Python 3 not found. Install it from python.org or set `$env:PYTHON_EXE." }
}
& $python run_pipeline.py
exit $LASTEXITCODE
