# ----------------------------------------------------------------------------
# Compila y mide el benchmark de Rust en Windows (nativo).
# Uso (desde cualquier carpeta):
#   powershell -ExecutionPolicy Bypass -File .\scripts\run_rust_windows.ps1
# Requisitos:
#   - rustc en el PATH (rustup)
#   - un linker MinGW-w64 (gcc) accesible en el PATH
# ----------------------------------------------------------------------------
param(
    [int]$Runs = 3,
    [string]$Rustc = "$env:USERPROFILE\.cargo\bin\rustc.exe"
)

$ErrorActionPreference = 'Stop'

$moduleDir = Split-Path -Parent $PSScriptRoot
$rustFile  = Join-Path $moduleDir 'rust\matmul.rs'
$binDir    = Join-Path $moduleDir 'bin'
$resDir    = Join-Path $moduleDir 'resultados'
$exe       = Join-Path $binDir 'matmul_rust.exe'

New-Item -ItemType Directory -Force -Path $binDir, $resDir | Out-Null

Write-Host "== Compilando Rust (opt-level=3, target-cpu=native) =="
& $Rustc $rustFile -C opt-level=3 -C target-cpu=native -o $exe
if ($LASTEXITCODE -ne 0) { throw "Falló rustc" }

$rows = @()
for ($run = 1; $run -le $Runs; $run++) {
    $tmp = Join-Path $env:TEMP "rust_matmul_$run.txt"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath $exe -NoNewWindow -PassThru -RedirectStandardOutput $tmp
    $peak = 0L
    while (-not $p.HasExited) {
        try {
            $p.Refresh()
            if ($p.WorkingSet64 -gt $peak) { $peak = $p.WorkingSet64 }
        } catch { }
        Start-Sleep -Milliseconds 10
    }
    $p.WaitForExit()
    $sw.Stop()
    try { if ($p.PeakWorkingSet64 -gt $peak) { $peak = $p.PeakWorkingSet64 } } catch { }

    $out = Get-Content $tmp -Raw
    $ms = [double]([regex]::Match($out, 'tiempo_ms=([0-9.]+)').Groups[1].Value)
    $sum = [regex]::Match($out, 'checksum=([0-9.]+)').Groups[1].Value
    $peakMb = [math]::Round($peak / 1MB, 3)
    $wallMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 3)

    Write-Host ("Run {0}: interno={1:N3} ms  pared={2:N3} ms  pico={3:N3} MB  checksum={4}" -f $run, $ms, $wallMs, $peakMb, $sum)
    $rows += [pscustomobject]@{
        lenguaje = 'Rust'
        entorno  = 'Windows 10 nativo'
        run      = $run
        tiempo_ms = $ms
        pared_ms  = $wallMs
        memoria_mb = $peakMb
        checksum   = $sum
    }
}

$csv = Join-Path $resDir 'rust_windows.csv'
$rows | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
$avgMs = ($rows | Measure-Object tiempo_ms -Average).Average
$avgMb = ($rows | Measure-Object memoria_mb -Average).Average
Write-Host ("PROMEDIO Rust/Windows: {0:N3} ms  {1:N3} MB" -f $avgMs, $avgMb)
Write-Host "Resultados: $csv"
