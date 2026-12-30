#Requires -Version 5.1
function Get-TGFPointerDefinitions {
    @(
        @{ Id='TGF-USER-KEYSPEED'; Label='Tastatur · Wiederholgeschwindigkeit'; Path='HKCU:\Control Panel\Keyboard'; Name='KeyboardSpeed'; Minimum=0; Maximum=31; Kind='String' }
        @{ Id='TGF-USER-KEYDELAY'; Label='Tastatur · Wiederholverzögerung'; Path='HKCU:\Control Panel\Keyboard'; Name='KeyboardDelay'; Minimum=0; Maximum=3; Kind='String' }
        @{ Id='TGF-USER-WHEEL'; Label='Mausrad · Zeilen'; Path='HKCU:\Control Panel\Desktop'; Name='WheelScrollLines'; Minimum=0; Maximum=20; Kind='String' }
        @{ Id='TGF-USER-HWHEEL'; Label='Mausrad · horizontale Zeichen'; Path='HKCU:\Control Panel\Desktop'; Name='WheelScrollChars'; Minimum=0; Maximum=20; Kind='String' }
        @{ Id='TGF-USER-DBLSPEED'; Label='Doppelklick · Intervall in ms'; Path='HKCU:\Control Panel\Mouse'; Name='DoubleClickSpeed'; Minimum=200; Maximum=900; Kind='String' }
        @{ Id='TGF-USER-DBLWIDTH'; Label='Doppelklick · Breite in Pixeln'; Path='HKCU:\Control Panel\Mouse'; Name='DoubleClickWidth'; Minimum=1; Maximum=20; Kind='String' }
        @{ Id='TGF-USER-DBLHEIGHT'; Label='Doppelklick · Höhe in Pixeln'; Path='HKCU:\Control Panel\Mouse'; Name='DoubleClickHeight'; Minimum=1; Maximum=20; Kind='String' }
        @{ Id='TGF-USER-PRINT'; Label='Drucktaste · Bildschirmaufnahme öffnen'; Path='HKCU:\Control Panel\Keyboard'; Name='PrintScreenKeyForSnippingEnabled'; Minimum=0; Maximum=1; Kind='DWord' }
    ) | ForEach-Object { [pscustomobject]$_ }
}
function Get-TGFPointerTarget {
    param([Parameter(Mandatory)][string]$Id,[Parameter(Mandatory)][int]$Value)
    $item=@(Get-TGFPointerDefinitions | Where-Object Id -eq $Id)
    if($item.Count -ne 1 -or $Value -lt $item[0].Minimum -or $Value -gt $item[0].Maximum){throw 'Ungültige Einstellung oder Wert.'}
    $valueData=if($item[0].Kind -eq 'String'){[string]$Value}else{[int]$Value}
    return @{Path=$item[0].Path;Name=$item[0].Name;Exists=$true;Kind=$item[0].Kind;Value=$valueData}
}
function Get-TGFPointerCurrent {
    param([string]$Id)
    $item=@(Get-TGFPointerDefinitions | Where-Object Id -eq $Id)
    if($item.Count -ne 1){throw 'Unbekannte Einstellung.'}
    $target=Get-TGFPointerTarget -Id $Id -Value $item[0].Minimum
    return Read-TGFRegistryValue $target
}
function Set-TGFPointerSetting {
    param([string]$Id,[int]$Value,[switch]$Undo)
    Assert-TGFWriteAccess
    $target=Get-TGFPointerTarget -Id $Id -Value $Value
    Invoke-TGFRegistryChange -Id $Id -Plan @($target) -Undo:$Undo
    $message='Abmelden oder Programm neu starten, damit die Einstellung übernommen wird.'
    if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){$message=[TgfLanguage]::Text($message)}
    return @{Success=$true;Id=$Id;Undo=[bool]$Undo;Message=$message}
}
