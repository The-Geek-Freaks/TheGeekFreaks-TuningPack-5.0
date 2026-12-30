[Deutsch](README.md) · **English**

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
  <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5.0 · Analyze, adjust and measure Windows" width="100%">
</picture>

<h1 align="center">TGF Tuning Pack 5.0</h1>

<p align="center"><strong>Windows 10 &amp; 11 · Linux · macOS · German / English</strong></p>

<p align="center">
  <a href="#getting-started"><strong>Get started</strong></a> &nbsp;·&nbsp;
  <a href="#whats-included">Tools</a> &nbsp;·&nbsp;
  <a href="docs/Handbuch.md">Manual (German)</a> &nbsp;·&nbsp;
  <a href="docs/WinUtil-Vergleich.md">WinUtil comparison (German)</a> &nbsp;·&nbsp;
  <a href="https://thegeekfreaks.de/tuning-pack/">The Geek Freaks</a>
</p>

<p align="center"><a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><strong>Downloads and SHA-256 checksums for all platforms</strong></a></p>

> [!IMPORTANT]
> **Windows** · [Version 5.0 with EXE, ZIP and checksums](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0). The first build is not digitally signed. [Static cover image](docs/tgf5-hardware.png)
>
> **Linux and macOS** · [Desktop edition with leaderboards, profiles, packages and undo](desktop/README.md#english). The screenshots and instructions below describe the Windows edition.

| I want to … | Start here |
| --- | --- |
| Get guided through the first steps | **Get started** (Einfach starten) → select a goal → review the preview |
| Investigate stuttering | **Game analysis** (Spielanalyse) → load existing frame-time data |
| Compare DNS servers | **DNS test** → choose a filter purpose → compare median and p95 |
| Inspect settings shared on a leaderboard | **Leaderboards & profiles** → choose an entry → **Check profile** |
| Set up Windows again | **Windows setup** → **Apps & queue** or a setup plan |

## A look at the pack

![TGF Tuning Pack 5.0 dashboard and tools](docs/dashboard-5-en.png)

The dashboard shows local system information and provides access to the tool areas. Search for tools by name or keyword and save frequently used features as favorites.

## Getting started

**Switch language** with the **DE / EN** button in the top-right corner. TGF remembers the choice for your Windows account. You can also start the extracted application with `.\TGF5.exe -Language en` or `.\TGF5.exe -Language de`.

1. Extract the complete ZIP into a writable folder and open **TGF5.exe**. A separately built portable **TGF-Tuning-Pack-5.0.exe** creates its own program folder.
2. Choose **Get started** for guidance. Under **Tweaks & profiles**, browse individual settings and profiles.
3. Read the preview and effects of your selections. Check whether each action starts immediately or asks for another confirmation. Some functions require administrator rights.
4. Check the result and keep your local backups. Where a backup is supported, its corresponding tool provides the rollback option.

On an unstable PC, **Stability check** (Stabilitätscheck) is a useful starting point. Load tests and changes to process affinity are not a sensible first step on an unstable system.

## What's included

**53 registered modules · 52 main cards · 27 profiles · 1,694 catalog IDs · 31 DNS profiles · 25 adapter profiles**

The additional registered GameTrials module, with its individual Cyberpunk 2077 view, is available in the Gaming Center. Hardware, Windows version and drivers determine which actions are available on your PC.

| Area | What you can do |
| --- | --- |
| **Optimization** | Guided setup with an optional 15-question assistant, tweaks and profiles, details and checks for individual legacy actions |
| **Windows setup** | Select and preview apps in **Apps & queue**, manage updates, create setup plans, review features, open repair tools and prepare a PC migration |
| **Gaming & devices** | Game profiles, input and display diagnostics, frame budget, Hardware Doctor and gaming checks |
| **System & network** | DNS and network diagnostics, adapter and TCP options, power plans, startup items and stability history |
| **Studio** | OBS logs, audio and application volumes, devices and driver traces |
| **Benchmarks** | System and practical tests, 3D rendering, frame times, DPC/interrupt counters and controlled comparisons |

![English guided setup with a review of the proposed settings](docs/guide-5-en.png)

The **Get started** assistant lets you skip questions, change answers and read the reasons behind suggestions. Under **Pro mode → Plugins**, built-in local checklists cover gaming, networking and streaming. The checklists themselves do not make changes.

The interface supports German and English, but translation is incomplete in some modules. Text supplied by Windows and hardware vendors may remain in another language. German labels are included here to help you find tools if a screen has not yet been translated.

### Settings in context

The catalog provides descriptions, quality information and previews for supported entries. **Tweak review** lists 65 blocked legacy IDs: 58 rows provide a reviewable individual action or alternative, while seven provide a diagnostic. Availability and rollback depend on the PC's state; multiple IDs may refer to the same setting.

TGF saves the original state for many supported changes. **Not every action can be undone automatically.** Removing apps, cleaning files, running external installers and certain system operations can have separate consequences. The relevant dialog and the [manual](docs/Handbuch.md#rücknahme-und-ältere-profile) explain the available rollback path.

### If an installation fails

Select one app in **Apps & queue**, choose **Install** and select **Review alternative source**. This option supports AIMP, ES-DE, TeamSpeak 6 Beta, Internet Download Manager, Virtual Desktop Streamer, Process Explorer and HxD. Review the version, source and SHA-256 before downloading. You decide separately whether to open the setup. Process Explorer is portable. For HxD, TGF checks an unsigned installer from a mirror against the archive hash in the [Microsoft WinGet manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/MHNexus/HxD/2.5/MHNexus.HxD.installer.yaml) and a separate hash for the extracted file.

A checksum mismatch stops the download. An installer may finish after WinGet returns or leave portable files outside the inventory. Refresh the inventory before retrying. Store apps may require your approval of source and package terms and may share your region with Microsoft.

### Undoing changes

The **WinUtil actions** view covers 120 actions with 316 choices. Every preview explains the recovery path or its limits. TGF offers undo for 202 choices when the required records and system state are available. Review the same selection again to check whether a backup can be restored. The personal telemetry option affects only the active user. It leaves services and machine policies unchanged.

- **Windows features** records the original state of the selected components and dependencies. Windows may require a restart. Return to the same selection to review and continue. Additional components observed during installation require separate approval before removal. Unrelated or later changes can block undo.
- **Windows apps** can be registered again for the current account when TGF has a matching removal record and Windows still lists the original package. **Provision again** is a separate, confirmed operation for apps previously removed from provisioning by TGF. It may affect existing accounts and prior opt-outs. It does not restore deleted app data or individual installations across accounts.
- **Windows AI** has separate controls for CoreAI and the local Edge model. Windows may reject a CoreAI status change. Edge may delete an existing model file. Undo restores the original policy only.
- **Windows setup → Microsoft Defender** shows the protection status, registered antivirus providers and a short sample of process load.
- **Classic TCP/IP reset** asks for two confirmations. On verified Windows builds it temporarily grants local administrators permission to delete the NSI 26 network key. After restarting, repeat the preview to verify the original permissions, adapters and route. There is no automatic undo for this reset.
- **Network repair** offers an optional **Advanced · Reinstall network adapters** path for both TCP/IP actions on eligible DHCP systems. It disconnects the PC and may affect VPN software or custom networking. Save your settings first, work locally and run the same preview again after a manual restart.
- **RegBack** checks all five files for recent timestamps and nonzero sizes. Keep an independent backup. TGF does not perform a full recovery test.
- **.NET Framework 3.5** can use Windows Update or a matching local Windows installation source. Removing the feature may leave downloaded files in the component store.

### Network tools

The DNS comparison includes **31 provider profiles**. Encrypted DNS-over-HTTPS queries can be tested separately with six providers. The network lab offers **25 adapter profiles**. Individual changes are offered only for options clearly reported by the driver. The separate TCP and UDP lab contains **14 global options**. Experimental values can affect connectivity or performance; review the target, preview and backup before making changes.

![Adapter analysis in a Windows VM showing an Ethernet adapter and driver values](docs/adapter-5.png)

TGF indicates when the driver already matches a selected profile. In the example, RSS is already active, so no change is recommended. A LAN throughput test requires a reachable peer.

<details>
<summary>How do I read the DNS comparison?</summary>

![DNS test in a Windows VM showing primary and secondary servers, median and p95](docs/dns-5.png)

The median describes typical waiting time. For a provider comparison, the slower p95 of the two servers matters too; providers with missing results are excluded. The test measures name resolution. The network path to a game server determines game latency.

</details>

### Measure and compare

The system benchmark, practical tests and game analysis answer different questions. For comparisons, use the same hardware, power supply, scene and measurement method wherever possible. The A/B/A effectiveness test measures a supported setting between two baseline measurements.

**DPC & Interrupts** reads Windows counters for rates and CPU usage. To see individual durations by driver, import an event-level WPA CSV. The live counters alone cannot identify individual driver execution times or causes.

Game analysis reads existing frame-time files and reports the average, 1% low, 0.1% low and occurrences over a selected frame budget. Synthetic measurements apply to their specific test workload and do not promise game FPS.

### Leaderboards and profiles

![Leaderboards and profiles in TGF Tuning Pack 5.0](docs/toplisten-5.png)

Choose **System**, **CPU**, **DNS** or **Profiles** and load a time period. Gold, Silver and Bronze mark the top three measured scores. The profile gallery lists the newest submissions first.

- **Use another person's settings** – select a result with shared tweaks and choose **Check profile**. Review the local compatibility checks, then open the selection in the catalog or save it as JSON. Unknown or blocked IDs prevent import. The preview does not apply changes.
- **Share a file offline** – choose a local JSON file under **Profiles** and select **Review locally**. Save a new file containing just the format version, profile name and validated tweak IDs. No information is published.
- **Connection interrupted** – the last results for the same period stay visible in the open window with a timestamp and an offline warning. Refresh them before importing a profile. Publication and removal requests are never replayed automatically. Check **My entries** if the outcome is uncertain.

## Requirements

- Windows 10 x64, build 17763 or newer, or Windows 11 x64
- Windows PowerShell 5.1 and .NET Framework 4.7.2 or newer
- A writable folder for the portable version
- Administrator rights for changes marked as requiring them
- Suitable hardware, drivers or additional components depending on the tool. A LAN throughput test, for example, needs a peer.

On Windows 10 the DNS.SB HTTPS test uses the bundled Rust engine with TLS 1.3 and Windows certificate validation. It requires a direct connection. If a proxy is mandatory, the result may be unavailable. [Native build instructions in German](docs/Handbuch.md#den-nativen-kern-selbst-bauen) · [Rust licenses](docs/Native-LICENSES.txt)

The WPF interface uses PowerShell modules and a bundled native core. Rust does not need to be installed to use the application. The default build is unsigned. A local test signature does not establish a publicly verified publisher. Check the source, checksum and signature in file properties before running the program.

## Data, tests and limits

TGF stores settings, journals and backups under <code>%LOCALAPPDATA%\TGF5</code>. Some network adapter backups are under <code>%LOCALAPPDATA%\TGF</code>. Keep these files for as long as you may need to undo changes.

Local previews and the offline configurator do not require a TGF server. Network tests, package management, updates and online features can connect to external services when used. Some actions can change existing settings, applications or files. Review each preview and confirm only actions whose effects you want.

Depending on the feature, repository tests cover parsers, selections, rollback, simulated states and parts of the interface. A passing test does not guarantee behavior on every Windows version or hardware configuration. [Measurement methods](docs/Messverfahren.md) explain what benchmarks measure and the limits of their results (German).

### Practical evidence

All 27 profiles were tested individually on Windows 10 Pro, Windows 11 Pro and Windows 11 Enterprise LTSC. TGF rolled back 487 logged changes; Windows 10 skipped two Windows 11 settings. These tests demonstrate rollback of those profile actions. Whether your own PC becomes faster can be investigated with the **Wirksamkeitstest** (effectiveness test).

## Documentation

The detailed documentation is currently in German.

- [Manual](docs/Handbuch.md) – getting started, tools, profiles, rollback and command line
- [Measurement methods](docs/Messverfahren.md) – metrics and test limitations
- [Source review](docs/Quellencheck.md) – context for researched settings
- [WinUtil comparison](docs/WinUtil-Vergleich.md) – feature comparison and differences
- [Changelog](CHANGELOG.md) · [License](LICENSE)

## Code signing policy

[Build and signing procedure](docs/SignPath.md). A local test signature does not establish a publicly verified publisher identity. The project has no SignPath certificate or approval yet.

## Development

Source code, build scripts and tests are in the repository. Open [config-builder.html](config-builder.html) locally to use the offline configurator. The <code>scripts</code> folder contains scripts for building the launcher and creating a package. See the [manual](docs/Handbuch.md#entwicklung) for requirements and checks.

The project builds on earlier Tuning Packs from The Geek Freaks. The [GPL-3.0 license](LICENSE) and notices for incorporated components are included in the repository.

<p align="center"><strong>The Geek Freaks</strong><br>
  <a href="https://thegeekfreaks.de/tuning-pack/">Project page</a> ·
  <a href="https://tgf.click/discord">Community</a>
</p>
