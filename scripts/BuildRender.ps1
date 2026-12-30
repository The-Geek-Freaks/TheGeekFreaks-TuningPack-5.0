#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$compiler = (Get-Command g++.exe -ErrorAction Stop).Source
$windres = Join-Path (Split-Path -Parent $compiler) 'windres.exe'
if (!(Test-Path -LiteralPath $windres -PathType Leaf)) { throw 'windres.exe is missing from the compiler directory.' }
$source = Join-Path $PSScriptRoot 'RenderBench.cpp'
$output = Join-Path $root 'src\core\TGF5.RenderBench.exe'
$resource = [IO.Path]::GetTempFileName()
try {
    & $windres -i (Join-Path $PSScriptRoot 'BenchmarkVersion.rc') -o $resource -O coff
    if ($LASTEXITCODE -ne 0) { throw "Render benchmark resource build failed ($LASTEXITCODE)" }
    & $compiler -std=c++17 -O2 -static -static-libgcc -static-libstdc++ -s $source $resource -o $output -ld3d11 -ldxgi -ld3dcompiler -lole32 -luuid
    if ($LASTEXITCODE -ne 0) { throw "Render benchmark build failed ($LASTEXITCODE)" }
} finally { Remove-Item -LiteralPath $resource -Force -ErrorAction Stop }
Write-Output "Built $output"
