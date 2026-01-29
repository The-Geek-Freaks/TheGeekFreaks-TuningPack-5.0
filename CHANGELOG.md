# Changelog

All notable changes to TGF Tuning Pack 5.0 will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [5.0.3] - 2026-01-29

### 🔥 Major Features

#### Added
- **🥋 Smart Optimization** - AI-like system analysis with automatic optimal tweaks
  - Full hardware scan (CPU, GPU, RAM, Storage, Network)
  - Software profile detection (Gaming, Creative, Developer)
  - Intelligent tweak selection based on system profile
  - Automatic Hardcore 10GbE activation for high-speed NICs
  - Progress tracking with real-time UI updates
  - Automatic backup creation

- **🔥 Hardcore 10GbE NIC Optimization** - Kernel-level network tweaks
  - Phase 1: WFP Stealth Mode disable, Network Throttling OFF, SystemResponsiveness = 0
  - Phase 2: TCP Stack (Autotuning experimental, Heuristics OFF, ECN, DCA/DDIO, RSS, Timestamps)
  - Phase 3: Per-Interface (TcpAckFrequency=1, TcpDelAckTicks=0, TCPNoDelay=1)
  - Phase 4: Hardware (Receive/Transmit Descriptors maximized, PacketDirect)
  - Automatic registry backup before changes
  - Integrated into Smart Optimization for 10GbE+ NICs

- **🔗 NIC Bonding/Teaming** - Link Aggregation for Windows 10/11
  - Hyper-V SET (Switch Embedded Teaming) support
  - LBFO (Load Balancing Failover) detection
  - Automatic Hyper-V installation wizard
  - Bondable NIC detection (same speed/media type)
  - Team creation with LACP/Static/SwitchIndependent modes
  - Intel ANS detection

- **🎓 Interactive Onboarding Tour** - First-time user guidance
  - 6-step guided tour (60 seconds)
  - Feature highlights with tab switching
  - Bilingual (DE/EN)
  - Auto-skip after first completion

- **📊 Before/After Comparison Widget** - Visual performance tracking
  - Dashboard widget showing score improvement
  - Percentage gain calculation
  - Auto-show after both benchmarks completed

- **🏆 Social Features & Achievements**
  - Achievement system (First Steps, Benchmark Master, Network Ninja, etc.)
  - Share scores to clipboard
  - Community statistics API integration

#### Improved
- **🎚️ Toggle-Switches** - Now directly apply/undo tweaks on click
  - Race condition prevention (disable during operation)
  - Real-time status feedback
  - Automatic journal entries

- **📝 Journal System** - Unified schema for all operations
  - NIC Tuning now writes journal entries
  - Hardcore NIC Tuning tracked
  - Smart Optimization logged
  - Type-based filtering (Tweak, NIC, HardcoreNIC, SmartOpt, Profile)

- **🎨 UI/UX Enhancements**
  - Breadcrumb navigation for context awareness
  - NIC Tuner button hierarchy (Hero → Secondary → Tertiary)
  - Smart Optimization button redesigned (better contrast)
  - Tags with dark background for readability
  - Rocket emoji visible in buttons

- **📊 Benchmark Improvements**
  - Cancel button for aborting running benchmarks
  - GPU benchmark intensified (4 threads, 2048px bitmaps, 8 seconds)
  - Fixed CPU multi-thread result aggregation
  - Fixed CallDepthOverflow recursion bug
  - Removed circular dependency (local Get-TGFSystemInfo)

#### Fixed
- **PowerShell 5.1 Compatibility** - Removed ternary operators (?:)
- **XAML Syntax** - Fixed CSS linear-gradient → WPF LinearGradientBrush
- **Variable Parsing** - Fixed `$profileName:` → `${profileName}:`
- **Duplicate XAML** - Removed duplicate Border.Background elements
- **Missing Imports** - Added SystemProbe.ps1 import to MainWindow.ps1
- **Benchmark Errors** - Fixed Get-TGFSystemInfo not found
- **Smart Optimization Crash** - Fixed runspace module loading order
- **Input Validation** - Added regex validation for NIC Bonding team names

#### Security
- **Registry Backup** - Automatic backup before Hardcore NIC tweaks
- **Input Validation** - Prevent injection attacks in user inputs
- **Edge-Case Handling** - Checks for no NICs, VPN-only adapters

### 🧪 Testing & Quality

#### Added
- **Unit Tests** - Pester framework tests for core functions (`tests/Core.Tests.ps1`)
- **Code Quality Audit** - 5-department professional review

### 📚 Documentation

#### Added
- **JournalSchema.ps1** - Unified journal entry format documentation
- **OnboardingTour.ps1** - Interactive tutorial system
- **SocialFeatures.ps1** - Achievements and sharing functionality
- **BenchmarkCancelHandler.ps1** - Modular cancel logic

#### Updated
- **README.md** - Documented all new features
- **Version bumped** - 5.0.0 → 5.0.3

---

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
