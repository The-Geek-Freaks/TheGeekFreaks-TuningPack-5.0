#Requires -Version 5.1
# MinersWin / TGF Mouse Tuning Pack 1.0, Windows 10 + 8 TGFMOUSEFIX *.reg
# Each curve consists of five little-endian 64-bit points. Only affect HKCU.
function Get-TGFDisplayScale {
    if (-not ('TGF.Display' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace TGF {
    public static class Display {
        [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
        [DllImport("user32.dll")] static extern uint GetDpiForSystem();
        public static uint ReadDpi() {
            IntPtr previous = SetThreadDpiAwarenessContext(new IntPtr(-2));
            if (previous == IntPtr.Zero) throw new InvalidOperationException("DPI context unavailable.");
            try { return GetDpiForSystem(); }
            finally { SetThreadDpiAwarenessContext(previous); }
        }
    }
}
"@
    }
    return ([TGF.Display]::ReadDpi() * 100 / 96)
}

function Get-TGFMousePlan {
    param([double]$Scale)
    $steps = @{
        100 = 0x0cccc0; 125 = 0x100000; 150 = 0x133330; 175 = 0x166660
        200 = 0x199990; 225 = 0x1cccc0; 250 = 0x200000; 300 = 0x266660; 350 = 0x2cccc0
    }
    if ($Scale -ne [int]$Scale -or -not $steps.ContainsKey([int]$Scale)) {
        throw "Keine TGF-Originalkurve für $Scale % Windows-Systemskalierung."
    }
    $key = 'HKCU:\Control Panel\Mouse'
    @{ Path = $key; Name = 'MouseSensitivity'; Kind = 'String'; Value = '10'; Exists = $true }
    foreach ($axis in 'X','Y') {
        $step = if ($axis -eq 'X') { $steps[[int]$Scale] } else { 0x380000 }
        [byte[]]$bytes = foreach ($point in 0..4) { [BitConverter]::GetBytes([long]($point * $step)) }
        @{ Path = $key; Name = "SmoothMouse$($axis)Curve"; Kind = 'Binary'; Value = $bytes; Exists = $true }
    }
}

function Set-TGFMouseFix {
    Invoke-TGFRegistryChange -Id TGF-MOU-002 -Plan @(Get-TGFMousePlan (Get-TGFDisplayScale))
}
function Test-TGFMouseFix {
    Test-TGFRegistryPlan @(Get-TGFMousePlan (Get-TGFDisplayScale))
}
function Undo-TGFMouseFix {
    param([switch]$KeepSnapshot)
    # Display scaling can change after Apply. Identify a known curve by its
    # actual bytes rather than guessing that the user applied the 100% curve.
    $plan=@(Get-TGFMousePlan 100)
    $actual=Read-TGFRegistryValue $plan[1]
    foreach ($scale in 100,125,150,175,200,225,250,300,350) {
        $candidate=@(Get-TGFMousePlan $scale)
        if(Test-TGFRegistryEqual $actual $candidate[1]){$plan=$candidate;break}
    }
    Invoke-TGFRegistryChange -Id TGF-MOU-002 -Plan $plan -Undo -KeepSnapshot:$KeepSnapshot
}
