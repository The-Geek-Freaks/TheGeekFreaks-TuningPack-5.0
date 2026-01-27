# Changelog

All notable changes to TGF Tuning Pack 5.0 will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [5.0.2] - 2026-01-27

### 🔄 Major Infrastructure Update

#### Changed
- **REST API Migration**: Replaced legacy FTP-based CDN with secure REST API
  - New endpoint: `https://tp5.tgfsense.work`
  - HMAC-SHA256 authentication for all API calls
  - Rate limiting: 30 requests/minute per hardware ID
- **API Secret Security**: Moved hardcoded secrets to environment variables
  - Use `$env:TGF_API_SECRET` for custom deployments
  - Secure fallback for development environments

#### Fixed
- **News Tab**: Fixed API endpoint, now loads correctly from REST API
- **Plugin Store**: Fixed empty array handling, no more false "CDN unavailable" messages
- **Duplicate Functions**: Consolidated `Get-TGFNews` and `Get-TGFUniqueHardwareId`
- **PS5.1 Compatibility**: Fixed byte array content handling in `Invoke-WebRequest`
- **Lint Warnings**: Renamed `$Error` → `$ErrorMsg`, `$profile` → `$profileData`

#### Removed
- **Legacy FTP Code**: Removed 170+ lines of deprecated FTP upload/download functions
- **Duplicate Exports**: Cleaned up module exports in CDNManager.ps1

#### Security
- API secrets no longer hardcoded in source files
- Improved HMAC signature generation for API authentication

---

## [5.0.1] - 2026-01-26

### Fixed
- **CLI Mode Selection**: Fixed CLI mode not launching when selected from mode dialog
- **Parameter Fix**: Changed `-CLI` to `-Mode CLI` for correct launcher invocation

### Improved
- **GitHub Release**: Added comprehensive README, CONTRIBUTING, LICENSE files
- **Documentation**: Professional GitHub-style documentation with badges and screenshots

---

## [5.0.0] - 2026-01-24

### 🎉 Initial Release

#### Core Features
- **Beginner Mode** with 10-question Setup Wizard
- **Pro Mode** with full tweak access
- **1000+ Tweaks** across 100+ category files
- **Full Reversibility** - Every change can be undone
- **System Restore Points** - Automatic backup before changes
- **Risk Classification** - Safe / Fast / Experimental levels

#### GUI
- **Modern Dark Theme** with WPF
- **Dashboard** with system info, quick actions, benchmark status
- **Tweaks Tab** with category browser and search
- **Profiles Tab** with pre-built optimization profiles
- **Plugins Tab** with Community Store
- **Tools Tab** with third-party tool integration
- **Benchmark Tab** with scoring and leaderboard
- **News Tab** with CDN feed
- **About Tab** with credits and links
- **Theme Toggle** (Dark/Light)
- **Language Selector** (DE/EN)

#### Compatibility System
- **Automatic Software Detection** - Scans 1000+ programs
- **90+ Incompatibility Rules** for:
  - Anti-Cheat (EAC, BattlEye, Vanguard, FACEIT)
  - Games (Valorant, Fortnite, Apex, PUBG, etc.)
  - Creative Software (Adobe, DaVinci, OBS)
  - VR (SteamVR, Oculus, ALVR)
  - Communication (Discord, Teams, Zoom)
  - Hardware (Printers, Bluetooth, USB)
  - Security (Norton, McAfee, Kaspersky)
  - Development (Docker, WSL, VMware)
- **Visual Warning** - Incompatible tweaks marked red
- **Wizard Integration** - Auto-skip unsafe tweaks

#### Benchmark & Leaderboard
- **5 Test Categories**: CPU, GPU, RAM, Disk, Latency
- **Before/After Comparison**
- **Global Leaderboard** via CDN
- **Score Upload** with nickname
- **Award System** (🏆 Gold, 🥈 Silver, 🥉 Bronze)

#### Plugin System
- **Community Store** with CDN + GitHub fallback
- **Plugin Manager** for install/update/remove
- **Developer Guide** (bilingual DE/EN)
- **Plugin SDK** with templates and examples
- **Status Badges** (Coming Soon, Available, Beta)

#### Profiles
- SanfterBoost (Beginner-safe)
- GamingLight (Low-latency gaming)
- PrivacyLight (Privacy basics)
- LatencyPro (Competitive gaming)
- DebloatPro (Aggressive cleanup)
- WorkstationPro (Productivity focus)
- UltimatePro (Maximum performance)

#### CDN Integration
- News feed from tp5.tgfsense.work
- Plugin index with automatic sync
- Leaderboard storage via REST API
- Local fallback for offline use

#### Quality of Life
- **GPU Detection Fix** - Filters DisplayLink/Virtual adapters
- **Easy Wizard Button** - Start wizard from Pro mode
- **Tweak Counter** - Shows total/active tweaks
- **Status Bar** - Real-time feedback
- **Logging System** - Timestamped logs

---

## [5.0.0-beta] - 2026-01-20

### Added
- Initial beta release
- Core tweak engine
- Basic GUI framework
- Profile system prototype

---

## [4.x] - Legacy

Previous versions maintained separately.
See: [TGF Tuning Pack 4.0](https://thegeekfreaks.de/tgf4)

---

**Full Documentation:** [thegeekfreaks.de/tgf5](https://thegeekfreaks.de/tgf5)  
**Discord:** [discord.gg/thegeekfreaks](https://discord.gg/thegeekfreaks)  
**GitHub:** [github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0)
