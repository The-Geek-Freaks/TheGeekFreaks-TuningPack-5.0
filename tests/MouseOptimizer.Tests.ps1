$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\src\core\TGFMousePlugin.ps1"
. "$PSScriptRoot\..\src\gui\MouseOptimizer.ps1"
if((Get-TGFMouseDpiEstimate -Counts 1000 -Centimeters 2.54) -ne 1000){throw 'Estimate calculation failed'}
try{Get-TGFMouseDpiEstimate -Counts 100 -Centimeters 0;throw 'Invalid distance accepted'}catch{if($_.Exception.Message -eq 'Invalid distance accepted'){throw}}
$owned=Join-Path ([IO.Path]::GetTempPath()) ('tgf-mouse-view-test-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($owned);$old=$env:LOCALAPPDATA;$env:LOCALAPPDATA=$owned
try{
 $exe=Join-Path $owned 'test.exe';[IO.File]::WriteAllText($exe,'not executable; fixture only')
 $path=Save-TGFMouseLocalProfile -Executable $exe -Speed 14 -Acceleration Off
 $data=Read-TGFMouseLocalProfile $path
 if($data.Executable -cne $exe -or $data.Speed -ne 14 -or $data.Acceleration -ne 'Off'){throw 'Profile roundtrip failed'}
 if(-not (Show-TGFMouseOptimizer -Language de -SelfTest).Success){throw 'German WPF failed'}
 if(-not (Show-TGFMouseOptimizer -Language en -SelfTest).Success){throw 'English WPF failed'}
 $calSource=Get-Content "$PSScriptRoot\..\src\gui\MouseCalibration.ps1" -Raw -Encoding UTF8
 if($calSource -notmatch 'GetRegisteredRawInputDevices' -or $calSource -notmatch 'Flags=0,Target=hwnd' -or $calSource -notmatch 'Add_Deactivated' -or $calSource -notmatch '\$w.IsActive' -or $calSource -match 'RIDEV_INPUTSINK|SetWindowsHookEx'){throw 'Calibration foreground/registration boundary missing'}
 if($calSource -notmatch '\$state.AbsX' -or $calSource -notmatch '\$state.Y'){throw 'Calibration direction checks missing'}
 'PASS mocked profiles, estimate arithmetic and DE/EN WPF self-tests'
}finally{$env:LOCALAPPDATA=$old;if((Split-Path $owned -Leaf) -match '^tgf-mouse-view-test-[0-9a-f]{32}$'){Remove-Item -LiteralPath $owned -Recurse -Force}}