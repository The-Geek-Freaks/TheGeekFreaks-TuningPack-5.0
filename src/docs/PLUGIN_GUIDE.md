# [+] TGF TUNING PACK 5.0 - PLUGIN DEVELOPER GUIDE
### Plugin installation and execution

Store installation requires an HTTPS download URL and valid Authenticode signatures on every PowerShell script in the package. Packages are installed disabled. Existing plugin directories are preserved, including when `-Force` is supplied. A missing or stale store URL produces an installation error.

Enable a plugin first, inspect its contents and publisher, then load it with `Import-TGFPlugin -PluginId <id> -ConfirmExecution`. For a local unsigned development plugin, use `-AllowUnsignedLocal` as well. This switch is your explicit decision to run the local code. A modified or otherwise invalid signature cannot be overridden. Plugins run with the permissions of TGF5 and are not sandboxed. Restarting TGF5 requires consent again. Changes to the main script after loading require another load.
# 🇬🇧 ENGLISH | 🇩🇪 DEUTSCH

---

# 🇬🇧 ENGLISH

## [F] PLUGIN STRUCTURE

Your plugin folder must contain these files:

```
MyAwesomePlugin/
├── plugin.json      ← REQUIRED: Plugin manifest (metadata)
├── main.ps1         ← REQUIRED: Main PowerShell script
├── README.md        ← OPTIONAL: Documentation for users
├── icon.png         ← OPTIONAL: 64x64 PNG icon
└── config.json      ← OPTIONAL: Default configuration
```

---

## 📄 PLUGIN.JSON - MANIFEST FILE

The manifest tells TGF5 everything about your plugin:

```json
{
  "id": "my-awesome-plugin",
  "name": "My Awesome Plugin",
  "nameDE": "Mein Tolles Plugin",
  "description": "Optimizes mouse input for competitive gaming with DPI detection",
  "descriptionDE": "Optimiert Maus-Eingabe für kompetitives Gaming mit DPI-Erkennung",
  "author": "YourName",
  "version": "1.0.0",
  "minTGFVersion": "5.0.0",
  "category": "gaming",
  "tags": ["mouse", "input", "latency", "gaming"],
  "riskLevel": "Safe",
  "homepage": "https://github.com/yourname/my-awesome-plugin",
  "dependencies": [],
  "permissions": ["registry", "services"]
}
```

### Field Reference:

| Field | Required | Description |
|-------|----------|-------------|
| `id` | ✅ | Unique identifier (lowercase, hyphens only) |
| `name` | ✅ | Display name in English |
| `nameDE` | ❌ | Display name in German |
| `description` | ✅ | What the plugin does (English) |
| `descriptionDE` | ❌ | Description in German |
| `author` | ✅ | Your name or team name |
| `version` | ✅ | Semantic version (X.Y.Z) |
| `minTGFVersion` | ✅ | Minimum TGF5 version required |
| `category` | ✅ | One of: `tweaks`, `tools`, `monitoring`, `gaming`, `privacy`, `network` |
| `tags` | ❌ | Array of searchable tags |
| `riskLevel` | ✅ | `Safe`, `Fast`, or `Experimental` |
| `permissions` | ❌ | Required permissions: `registry`, `services`, `files`, `network` |

---

## 📜 MAIN.PS1 - REQUIRED FUNCTIONS

Your main.ps1 MUST implement these 3 functions:

```powershell
#Requires -Version 5.1
<#
.SYNOPSIS
    TGF5 Plugin: My Awesome Plugin
.DESCRIPTION
    Detailed description of what your plugin does.
.NOTES
    Author: YourName
    Version: 1.0.0
#>

# Plugin configuration (loaded from config.json or defaults)
$script:PluginConfig = @{
    Enabled = $true
    Setting1 = "default"
}

function Initialize-Plugin {
    <#
    .SYNOPSIS
        Called once when the plugin is loaded by TGF5.
    .DESCRIPTION
        Use this to set up your plugin, check requirements, load config.
    #>
    
    Write-Host "[MyPlugin] Initializing..." -ForegroundColor Cyan
    
    # Load configuration if exists
    $configPath = Join-Path $PSScriptRoot "config.json"
    if (Test-Path $configPath) {
        $script:PluginConfig = Get-Content $configPath -Raw | ConvertFrom-Json
    }
    
    # Check requirements
    if (-not (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion")) {
        throw "This plugin requires Windows!"
    }
    
    Write-Host "[MyPlugin] Ready!" -ForegroundColor Green
    return @{ Success = $true }
}

function Invoke-PluginAction {
    <#
    .SYNOPSIS
        Main entry point - called when user runs your plugin.
    .PARAMETER Parameters
        Hashtable with action name and any user-provided options.
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$Parameters
    )
    
    $action = $Parameters.Action
    $dryRun = $Parameters.DryRun -eq $true
    
    Write-Host "[MyPlugin] Running action: $action (DryRun: $dryRun)" -ForegroundColor Cyan
    
    switch ($action) {
        "optimize" {
            return Invoke-Optimization -DryRun:$dryRun
        }
        "reset" {
            return Invoke-Reset -DryRun:$dryRun
        }
        default {
            return @{ Success = $false; Error = "Unknown action: $action" }
        }
    }
}

function Get-PluginInfo {
    <#
    .SYNOPSIS
        Returns metadata about your plugin for the TGF5 UI.
    #>
    return @{
        Name = "My Awesome Plugin"
        Version = "1.0.0"
        Author = "YourName"
        Actions = @(
            @{ Id = "optimize"; Name = "Optimize Settings"; Description = "Apply optimizations" }
            @{ Id = "reset"; Name = "Reset to Defaults"; Description = "Undo all changes" }
        )
        Config = $script:PluginConfig
    }
}

# ============================================
# YOUR CUSTOM FUNCTIONS BELOW
# ============================================

function Invoke-Optimization {
    param([switch]$DryRun)
    
    $changes = @()
    
    # Example: Modify a registry value
    $regPath = "HKCU:\Control Panel\Mouse"
    $regName = "MouseSensitivity"
    $newValue = "10"
    
    if ($DryRun) {
        $changes += "WOULD SET: $regPath\$regName = $newValue"
    } else {
        try {
            Set-ItemProperty -Path $regPath -Name $regName -Value $newValue -ErrorAction Stop
            $changes += "SET: $regPath\$regName = $newValue"
        } catch {
            return @{ Success = $false; Error = $_.Exception.Message }
        }
    }
    
    return @{
        Success = $true
        Message = "Optimization complete!"
        Changes = $changes
        RequiresReboot = $false
    }
}

function Invoke-Reset {
    param([switch]$DryRun)
    
    # Reset logic here
    return @{
        Success = $true
        Message = "Reset complete!"
        Changes = @("Reset all settings to defaults")
        RequiresReboot = $false
    }
}

# Export the required functions
Export-ModuleMember -Function Initialize-Plugin, Invoke-PluginAction, Get-PluginInfo
```

---

## ⚠️ RISK LEVELS EXPLAINED

| Level | Color | Description |
|-------|-------|-------------|
| **Safe** | 🟢 Green | No system changes, only reads data or changes user settings |
| **Fast** | 🟡 Yellow | Modifies system settings that can be easily reversed |
| **Experimental** | 🔴 Red | Deep system changes, may cause issues, requires reboot |

---

## 🧪 TESTING YOUR PLUGIN

```powershell
# 1. Load the plugin manager
. "C:\TGF5\src\plugins\PluginManager.ps1"

# 2. Load your plugin
$plugin = Import-TGFPlugin -PluginId "my-awesome-plugin" -ConfirmExecution -AllowUnsignedLocal

# 3. Test initialization
Initialize-Plugin

# 4. Test dry run
Invoke-PluginAction -Parameters @{ Action = "optimize"; DryRun = $true }

# 5. Test actual run
Invoke-PluginAction -Parameters @{ Action = "optimize" }
```

---

## 🚀 SUBMITTING YOUR PLUGIN

1. **Test thoroughly** - Run on multiple systems
2. **Create GitHub repo** - Include README with screenshots
3. **Submit PR** to: `github.com/TheGeekFreaks/TGF5-Community-Plugins`
4. **Wait for review** - We check for security and quality

---
---

# 🇩🇪 DEUTSCH

## [F] PLUGIN-STRUKTUR

Dein Plugin-Ordner muss diese Dateien enthalten:

```
MeinTollesPlugin/
├── plugin.json      ← ERFORDERLICH: Plugin-Manifest (Metadaten)
├── main.ps1         ← ERFORDERLICH: Haupt-PowerShell-Skript
├── README.md        ← OPTIONAL: Dokumentation für Benutzer
├── icon.png         ← OPTIONAL: 64x64 PNG Icon
└── config.json      ← OPTIONAL: Standard-Konfiguration
```

---

## 📄 PLUGIN.JSON - MANIFEST-DATEI

Das Manifest sagt TGF5 alles über dein Plugin:

```json
{
  "id": "mein-tolles-plugin",
  "name": "My Awesome Plugin",
  "nameDE": "Mein Tolles Plugin",
  "description": "Optimizes mouse input for competitive gaming",
  "descriptionDE": "Optimiert Maus-Eingabe für kompetitives Gaming mit DPI-Erkennung",
  "author": "DeinName",
  "version": "1.0.0",
  "minTGFVersion": "5.0.0",
  "category": "gaming",
  "tags": ["maus", "eingabe", "latenz", "gaming"],
  "riskLevel": "Safe",
  "homepage": "https://github.com/deinname/mein-tolles-plugin",
  "permissions": ["registry"]
}
```

### Feld-Referenz:

| Feld | Erforderlich | Beschreibung |
|------|--------------|--------------|
| `id` | ✅ | Eindeutige ID (Kleinbuchstaben, nur Bindestriche) |
| `name` | ✅ | Anzeigename auf Englisch |
| `nameDE` | ❌ | Anzeigename auf Deutsch |
| `description` | ✅ | Was das Plugin macht (Englisch) |
| `descriptionDE` | ❌ | Beschreibung auf Deutsch |
| `author` | ✅ | Dein Name oder Team-Name |
| `version` | ✅ | Semantische Version (X.Y.Z) |
| `category` | ✅ | `tweaks`, `tools`, `monitoring`, `gaming`, `privacy`, `network` |
| `riskLevel` | ✅ | `Safe`, `Fast` oder `Experimental` |
| `permissions` | ❌ | Benötigte Rechte: `registry`, `services`, `files`, `network` |

---

## ⚠️ RISIKO-STUFEN ERKLÄRT

| Stufe | Farbe | Beschreibung |
|-------|-------|--------------|
| **Safe** | 🟢 Grün | Keine Systemänderungen, liest nur Daten |
| **Fast** | 🟡 Gelb | Ändert Systemeinstellungen, leicht rückgängig |
| **Experimental** | 🔴 Rot | Tiefe Systemänderungen, kann Probleme verursachen |

---

## 🚀 PLUGIN EINREICHEN

1. **Gründlich testen** - Auf mehreren Systemen
2. **GitHub Repo erstellen** - Mit README und Screenshots
3. **PR einreichen** unter: `github.com/TheGeekFreaks/TGF5-Community-Plugins`
4. **Auf Review warten** - Wir prüfen Sicherheit und Qualität

---

## [M] SUPPORT & COMMUNITY

- **Discord:** discord.gg/thegeekfreaks
- **Dokumentation:** thegeekfreaks.de/tgf5/plugins
- **GitHub:** github.com/TheGeekFreaks/TGF5-Community-Plugins
- **YouTube:** youtube.com/@TheGeekFreaks

---

*© 2026 TheGeekFreaks - TGF Tuning Pack 5.0*
