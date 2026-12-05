# run_pipeline.ps1
# Runs the whole pipeline in order from the project folder:
#   generate CSVs -> staging -> schema -> ETL -> checks -> analysis
# Output of each SQL step is also saved to output/<step>.txt
#
# Usage (PowerShell, from the project folder):
#   .\run_pipeline.ps1
# Optional: set $env:MYSQL_EXE / $env:PYTHON_EXE to point at mysql.exe / python.exe.

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

# --- find mysql.exe -------------------------------------------------------
$mysql = $env:MYSQL_EXE
if (-not $mysql) {
    $cmd = Get-Command mysql -ErrorAction SilentlyContinue
    if ($cmd) { $mysql = $cmd.Source }
    elseif (Test-Path "D:\programms setup\MySQL\bin\mysql.exe") { $mysql = "D:\programms setup\MySQL\bin\mysql.exe" }
    else { throw "mysql.exe not found. Set `$env:MYSQL_EXE to its full path." }
}

# --- find a working Python 3 ---------------------------------------------
function Test-Python($exe) {
    try { $v = & $exe --version 2>&1; return ($LASTEXITCODE -eq 0 -and "$v" -match "Python 3") } catch { return $false }
}
$python = $env:PYTHON_EXE
if (-not $python) {
    foreach ($candidate in "python", "py", "C:\Program Files\PostgreSQL\15\pgAdmin 4\python\python.exe") {
        if (Test-Python $candidate) { $python = $candidate; break }
    }
    if (-not $python) { throw "Python 3 not found. Install it or set `$env:PYTHON_EXE." }
}

$cnf = "config/mysql_dw.cnf"
New-Item -ItemType Directory -Force output | Out-Null

Write-Host "== Step 1: generate synthetic CSV files (using $python)"
& $python generate_data.py
if ($LASTEXITCODE -ne 0) { throw "generate_data.py failed" }

$steps = "01_staging", "02_schema", "03_etl", "04_checks", "05_analysis"
foreach ($step in $steps) {
    Write-Host "== Running sql/$step.sql"
    # cmd.exe is used for the "<" input redirection (PowerShell has none)
    cmd /c "`"$mysql`" --defaults-extra-file=$cnf --table < sql\$step.sql 2>&1" |
        Tee-Object -FilePath "output/$step.txt"
    if ($LASTEXITCODE -ne 0) { throw "sql/$step.sql failed" }
}
Write-Host "== Done. Results saved in the output folder."
