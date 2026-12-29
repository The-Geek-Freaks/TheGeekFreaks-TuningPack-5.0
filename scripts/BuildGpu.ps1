#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$compiler = (Get-Command g++.exe -ErrorAction Stop).Source
$source = Join-Path $PSScriptRoot 'GpuBench.cpp'
$output = Join-Path $root 'src\core\TGF5.GpuBench.exe'
& $compiler -std=c++17 -O2 -static -static-libgcc -static-libstdc++ -s $source -o $output -ld3d11 -ldxgi -ld3dcompiler -lole32 -luuid
if ($LASTEXITCODE -ne 0) { throw "GPU benchmark build failed ($LASTEXITCODE)" }
Write-Output "Built $output"
