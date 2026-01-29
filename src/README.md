# 🚀 TheGeekFreaks Tuning Pack 5.0

> **The Ultimate Windows Tweaker** — Faster, Safer, Smarter.

![Version](https://img.shields.io/badge/version-5.0.3-purple)
![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011%20%7C%20LTSC-blue)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1+-blue)
![License](https://img.shields.io/badge/license-MIT-green)

---

## ✨ Features

### 🎯 Core Features
- **Beginner & Pro Modes** — Safe defaults for newcomers, full power for experts
- **1000+ Tweaks** — FPS, Latency, Privacy, Network, Debloat, Gaming, Audio, and more
- **🥋 Smart Optimization** — AI-like system analysis with automatic optimal tweaks
- **10-Question Setup Wizard** — Personalized profile recommendation for beginners
- **Full Reversibility** — Every change can be undone with 1-click rollback
- **System Restore Points** — Automatic backup before applying changes
- **Interactive Onboarding** — 60-second guided tour for first-time users

### 🔌 Plugin System
- **Community Store** — Browse and install community plugins
- **Plugin Developer SDK** — Create your own plugins with full documentation
- **CDN + GitHub Integration** — Automatic updates and fallback

### 📊 Benchmark & Leaderboard
- **System Benchmark** — Measure CPU, GPU, RAM, Disk, and Latency
- **Before/After Comparison** — See the impact of your tweaks
- **Global Leaderboard** — Compare your scores with the community

### 🛡️ Compatibility System
- **Automatic Software Detection** — Scans 1000+ installed programs
- **Anti-Cheat Protection** — Warns about tweaks that break games
- **Smart Filtering** — Incompatible tweaks are auto-skipped in Wizard

### 🌐 Network Optimization (NEW in 5.0.3)
- **🚀 Ultra Instinct NIC Tuner** — Vendor-specific network adapter optimization
- **🔥 Hardcore 10GbE Mode** — Kernel-level TCP/WFP tweaks for high-speed networks
- **🔗 NIC Bonding/Teaming** — Link aggregation with Hyper-V SET auto-installation
- **📶 Network Latency Testing** — Real-time ping tests to multiple targets
- **💾 NIC Backup/Restore** — Safe configuration snapshots

### 🎨 UI/UX Improvements (NEW in 5.0.3)
- **Breadcrumb Navigation** — Always know where you are
- **Before/After Comparison** — Visual performance improvement display
- **Toggle-Switches** — Direct apply/undo with single click
- **Multilingual** — English & German (DE/EN)
- **News Feed** — Latest updates from TheGeekFreaks
- **Dark/Light Theme** — Modern UI with theme toggle
- **Tools Integration** — LatencyMon, TCP Optimizer, and more

### 🏆 Social Features (NEW in 5.0.3)
- **Achievements System** — Unlock badges for milestones
- **Share Scores** — Copy benchmark results to clipboard
- **Community Stats** — See global usage statistics

---

## 🚀 Quick Start

```powershell
# Run as Administrator
Set-Location "C:\TGF5\src"
. .\gui\MainWindow.ps1
Start-TGFGui -Language de
```

### Command Line Options
```powershell
Start-TGFGui -Language de              # German, Mode Selection
Start-TGFGui -Language en              # English, Mode Selection
Start-TGFGui -BeginnerMode             # Direct to Beginner Wizard
Start-TGFGui -SkipModeSelection        # Direct to Pro Mode
```

---

## 📁 Project Structure

```text
TuningPack5/
├── src/
│   ├── core/           # TweakEngine, BenchmarkEngine, Logging
│   ├── catalog/        # 100+ Tweak category files (JSON)
│   ├── profiles/       # Pre-built profiles (Gaming, Privacy, etc.)
│   ├── plugins/        # Plugin Manager & Community Store
│   ├── gui/            # WPF GUI (MainWindow.ps1)
│   ├── data/           # Local news & plugin index
│   ├── docs/           # Plugin Developer Guide
│   └── Bilder/         # Images & Branding
├── Konzept             # Project concept document
├── CHANGELOG.md        # Version history
└── README.md           # This file
```

---

## 📊 Tweak Categories

| Category | Tweaks | Description |
|----------|--------|-------------|
| 🎮 FPS/Gaming | 200+ | Game Mode, GPU Priority, DirectX, Latency |
| 🔒 Privacy | 150+ | Telemetry, Tracking, Cortana, Ads |
| 🧹 Debloat | 100+ | Bloatware removal, Services, Tasks |
| 🌐 Network | 100+ | TCP/UDP, DNS, NIC Optimization |
| ⚡ Performance | 150+ | CPU, RAM, Disk, Power Plans |
| 🔊 Audio | 50+ | Latency, Exclusive Mode, Enhancements |
| 🖱️ Input | 50+ | Mouse, Keyboard, Controller |
| 🛡️ Security | 100+ | Defender, Firewall, Mitigations |

---

## ⚠️ Risk Levels

| Level | Icon | Description |
|-------|------|-------------|
| **Safe** | 🟢 | No risk, easily reversible, beginner-friendly |
| **Fast** | 🟡 | Minor risk, performance-focused, verify first |
| **Experimental** | 🔴 | High risk, experts only, may require reboot |

---

## 🔌 Creating Plugins

Click **"➕ Plugin erstellen"** in the Plugins tab for the full developer guide, or see `src/docs/PLUGIN_GUIDE.md`.

```powershell
# Minimal plugin structure
MyPlugin/
├── plugin.json    # Manifest
└── main.ps1       # Code
```

---

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Submit a Pull Request

**Bug Reports:** [GitHub Issues](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues)

---

## 📜 Legal

This software is provided "AS IS" without warranty. Use at your own risk.
Always create a System Restore Point before applying tweaks.

See [LICENSE](LICENSE) and [DISCLAIMER](DISCLAIMER.md) for details.

---

## 👏 Credits

- **Alexander Zuber-Jatzke** — Lead Developer
- **TheGeekFreaks Team** — Testing & Feedback
- **Community Contributors** — Tweak Research
- Inspired by: AtlasOS, ReviOS, SophiApp, Chris Titus Tech

---

## 💬 Community

- **Discord:** [discord.gg/thegeekfreaks](https://discord.gg/thegeekfreaks)
- **YouTube:** [@TheGeekFreaks](https://youtube.com/@TheGeekFreaks)
- **Website:** [thegeekfreaks.de](https://thegeekfreaks.de)

---

**© 2026 Alexander Zuber-Jatzke - TheGeekFreaks**

**Version:** 5.0.3  
**Compatibility:** Windows 10/11/LTSC (22H2+)  
**PowerShell:** 5.1+  
**Last Updated:** January 29, 2026
