[Deutsch](README.md) · **English** &nbsp; / &nbsp; [Downloads](#downloads) · [Windows](#windows) · [Linux & macOS](#linux--macos) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5.0 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><img alt="Release 5.0" src="https://img.shields.io/badge/Release-5.0-7546ee?style=flat-square&amp;logo=github"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><img alt="Downloads of v5.0 release files" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/v5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

**TGF Tuning Pack 5.0** helps you find the cause of stutter, compare DNS servers and test changes one at a time. Start with a baseline, review what will change, then measure again under the same conditions.

## Downloads

> **Release and source** · These links point to the published v5.0 packages. This page also documents the newer work on [main](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/tree/main). See the [Windows builds](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-build.yml) and [desktop builds](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-desktop.yml) for the corresponding checks.

| Platform | Download | Get started |
| --- | --- | --- |
| **Windows 10 / 11** | [**EXE**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.exe) · [ZIP](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip) | x64 · Run the EXE, or extract the ZIP and open `TGF5.exe`. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-Linux-arm64.tar.gz) | Extract and run `./tgf5` as your desktop user. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-macOS-amd64.zip) | Extract the ZIP and open the app. |

[**Release and SHA-256 checksums**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0) · [Verify a download](docs/SignPath.md#verify-a-download) · [Download page](https://thegeekfreaks.de/tuning-pack/#tgf5-release) · [Desktop guide](desktop/README.md#english)

> [!IMPORTANT]
> The Windows build is unsigned. The Mac app is ad hoc signed and has not been notarized by Apple. Check the source and SHA-256 before launch. Back up important data first. Some actions cannot be undone.

## What do you want to improve?

| Your goal | Where to start on Windows |
| --- | --- |
| Keep a stable setup | Open **System check**, then use **Get started** to review suggestions and side effects. |
| Bring back an alpha preset | Choose one of eight presets under **Tweaks & profiles → Original alpha presets**. [How to resolve old IDs](#bring-back-an-alpha-preset) |
| Try a single setting | Enable **Direct mode** under **Tweaks & profiles**. Each switch opens a review for that setting and waits for confirmation. |
| Investigate stutter | Open **Game analysis** and load an existing frame-time recording. Compare the same scene under the same conditions. |
| Investigate DNS delays | Run **DNS test**. Check failures, then compare the median and p95 for both servers in each pair. |
| Find an earlier change | Filter **Activity history** by type, ID or session. Open the corresponding tool to undo a supported change. |

**Tip** · Press **Ctrl+F** to search. Star a tool to keep it handy. With a tool focused, **Ctrl+D** adds or removes its star.

## Bring back an alpha preset

The eight original selections from [5.0.3-alpha](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/5.0.3) are included in `main`. You can also open your own JSON files. The **27 current profiles** remain available separately.

![Resolving the original Ultimate preset in the English Windows dialog](docs/alpha-profiles-en.png)

The original **Ultimate** contains 394 entries. Of these, 52 IDs have more than one possible meaning. For example, `TGF-FPS-009` referred to both Windows animations and the NVIDIA container. Select the intended setting or skip that entry. Blocked commands stay excluded.

You can also choose the **current 29-entry preset**. “Save a copy” opens the selection for review. Your original file is preserved and Windows settings stay unchanged until you confirm.

## New tools on main

- **Smart optimization** explains its suggested changes and checks whether Windows created a new restore point before applying them. If this fails, you decide whether to proceed with individual backups alone.
- **Companion tools** helps locate eight programs including CPU-Z, GPU-Z, HWiNFO and LatencyMon. Review the local file path, version, publisher and signature status before launching. Third-party programs are distributed separately.
- **Community statistics** summarizes visible entries from four public leaderboards by week, month or all time. Each list covers up to 100 entries.
- **Hyper-V and NIC teaming** shows the Windows edition, adapters and affected components. Supported systems can enable Hyper-V after confirmation and undo the wizard’s own installation. The UI keeps team creation and removal disabled.
- **Advanced tools** includes a guided tour, six achievements, PNG export for comparable runs and twelve plugins. These include per-app mouse presets, calibration to estimate counts per inch, per-EXE QoS rules and timed RGB sessions for compatible LampArray devices.

### First comparison

1. **Measure** · Run the DNS test. Check failed requests first, then compare the median and slower responses (p95).
2. **Change one setting** · Choose a provider and review both addresses. Keep the saved configuration for undo.
3. **Repeat** · Test again on the same connection. DNS results describe lookups and cannot predict game frame rates.

## Windows

**56 tools · 1,694 catalog IDs · 27 profiles · 31 DNS provider profiles · 25 adapter profiles**

The Windows catalog has 1,694 IDs. Several can refer to the same setting. **Get started** explains recommendations, while the search in **Pro mode** takes you straight to individual tools. Tools open inside the main window; **← Overview** returns. The gear holds language and window settings.

![TGF Tuning Pack 5.0 dashboard and tools](docs/dashboard-5-en.png)

### Getting started

**Switch language** with the **DE / EN** button in the top-right corner. TGF remembers the choice for your Windows account. You can also start the extracted application with `.\TGF5.exe -Language en` or `.\TGF5.exe -Language de`.

1. Run the **EXE** from a writable folder. If you chose the **ZIP**, extract it completely and open **TGF5.exe**.
2. Choose **Get started** for guidance. Under **Tweaks & profiles**, browse individual settings and profiles.
3. Read the preview and effects of your selections. Check whether each action starts immediately or asks for another confirmation. Some functions require administrator rights.
4. Check the result and keep your local backups. Where a backup is supported, its corresponding tool provides the rollback option.

On an unstable PC, **Stability check** (Stabilitätscheck) is a useful starting point. Load tests and changes to process affinity are not a sensible first step on an unstable system.

The **Get started** assistant lets you skip questions, change answers and read the reasons behind suggestions. Under **Advanced tools → Plugins**, install a local plugin, then select **Check and load** to see its actions.

The interface supports German and English, but translation is incomplete in some modules. Text supplied by Windows and hardware vendors may remain in another language. German labels are included here to help you find tools if a screen has not yet been translated.

### What's included

<details>
<summary><strong>Windows tools and tweak catalog</strong></summary>

The Windows app registers 57 modules. The main view has 56 tool cards. GameTrials is part of the Gaming Center.

| Area | What you can do |
| --- | --- |
| **Optimization** | Guided setup with an optional 15-question assistant, tweaks and profiles, details and checks for individual legacy actions |
| **Windows setup** | Select and preview apps in **Apps & queue**, manage updates, create setup plans, review features, open repair tools and prepare a PC migration |
| **Gaming & devices** | Game profiles, input and display diagnostics, frame budget, Hardware Doctor and gaming checks |
| **System & network** | DNS and network diagnostics, adapter and TCP options, power plans, startup items and stability history |
| **Studio** | OBS logs, audio and application volumes, devices and driver traces |
| **Benchmarks** | System and practical tests, 3D rendering, frame times, DPC/interrupt counters and controlled comparisons |

The Cyberpunk 2077 profile is in the Gaming Center. Available actions depend on Windows, hardware and drivers.

![English guided setup with a review of the proposed settings](docs/guide-5-en.png)

### Settings in context

The catalog provides descriptions, quality information and previews for supported entries. **Tweak review** lists 65 blocked legacy IDs: 58 rows provide a reviewable individual action or alternative, while seven provide a diagnostic. Availability and rollback depend on the PC's state; multiple IDs may refer to the same setting.

TGF saves the original state for many supported changes. **Not every action can be undone automatically.** Removing apps, cleaning files, running external installers and certain system operations can have separate consequences. The relevant dialog and the [manual](docs/Handbuch.md#rücknahme-und-ältere-profile) explain the available rollback path.

</details>

<details>
<summary><strong>Installation, Windows features and recovery</strong></summary>

### If an installation fails

Select one app in **Apps & queue**, choose **Install** and select **Review alternative source**. This option supports AIMP, ES-DE, TeamSpeak 6 Beta, Internet Download Manager, Virtual Desktop Streamer, Process Explorer and HxD. Review the version, source and SHA-256 before downloading. You decide separately whether to open the setup. Process Explorer is portable. For HxD, TGF checks an unsigned installer from a mirror against the archive hash in the [Microsoft WinGet manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/MHNexus/HxD/2.5/MHNexus.HxD.installer.yaml) and a separate hash for the extracted file.

A checksum mismatch stops the download. An installer may finish after WinGet returns or leave portable files outside the inventory. Refresh the inventory before retrying. Store apps may require your approval of source and package terms and may share your region with Microsoft.

### Undoing changes

The **WinUtil actions** view covers 120 actions with 316 choices. Every preview explains the recovery path or its limits. TGF offers undo for 202 choices when the required records and system state are available. Review the same selection again to check whether a backup can be restored. The personal telemetry option affects only the active user. It leaves services and machine policies unchanged.

- **Windows features** records the original state of the selected components and dependencies. Windows may require a restart. Return to the same selection to review and continue. Additional components observed during installation require separate approval before removal. Unrelated or later changes can block undo.
- **Windows apps** can be registered again for the current account when TGF has a matching removal record and Windows still lists the original package. **Provision again** is a separate, confirmed operation for apps previously removed from provisioning by TGF. It may affect existing accounts and prior opt-outs. It does not restore deleted app data or individual installations across accounts.
- **Windows AI** has separate controls for CoreAI and the local Edge model. Windows may reject a CoreAI status change. Edge may delete an existing model file. Undo restores the original policy only.
- **Windows setup → Microsoft Defender** shows the protection status, registered antivirus providers and a short sample of process load.

</details>

<details>
<summary><strong>DNS test, network adapters and TCP/IP</strong></summary>

The DNS comparison includes **31 provider profiles**. Encrypted DNS-over-HTTPS queries can be tested separately with six providers. The network lab offers **25 adapter profiles**. Individual changes are offered only for options clearly reported by the driver. The separate TCP and UDP lab contains **14 global options**. Experimental values can affect connectivity or performance; review the target, preview and backup before making changes.

![Adapter analysis in a Windows VM showing an Ethernet adapter and driver values](docs/adapter-5.png)

TGF indicates when the driver already matches a selected profile. In the example, RSS is already active, so no change is recommended. A LAN throughput test requires a reachable peer.

- **Classic TCP/IP reset** asks for two confirmations. On verified Windows builds it temporarily grants local administrators permission to delete the NSI 26 network key. After restarting, repeat the preview to verify the original permissions, adapters and route. There is no automatic undo for this reset.
- **Network repair** offers an optional **Advanced · Reinstall network adapters** path for both TCP/IP actions on eligible DHCP systems. It disconnects the PC and may affect VPN software or custom networking. Save your settings first, work locally and run the same preview again after a manual restart.
- **RegBack** checks all five files for recent timestamps and nonzero sizes. Keep an independent backup. TGF does not perform a full recovery test.
- **.NET Framework 3.5** can use Windows Update or a matching local Windows installation source. Removing the feature may leave downloaded files in the component store.

<details>
<summary>How do I read the DNS comparison?</summary>

![DNS test in a Windows VM showing primary and secondary servers, median and p95](docs/dns-5.png)

The median describes typical waiting time. For a provider comparison, the slower p95 of the two servers matters too; providers with missing results are excluded. The test measures name resolution. The network path to a game server determines game latency.

After each measurement TGF lists the three fastest providers whose primary and secondary servers answered completely, with median, p95 and filtering purpose. If all three filter, the fastest unfiltered provider is shown next to them. One click shows the adapter, the current and the new servers and applies the provider after your confirmation and the Windows prompt. TGF saves the current setting first, reads the new one back and tests name resolution. If no test name resolves, the previous setting is active again at once. **Restore previous DNS** returns to the starting point even after several changes. If someone else changed the DNS servers in the meantime, the saved setting stays untouched.

</details>

</details>

<details>
<summary><strong>Benchmarks, frame times and interrupts</strong></summary>

The system benchmark, practical tests and game analysis answer different questions. For comparisons, use the same hardware, power supply, scene and measurement method wherever possible. The A/B/A effectiveness test measures a supported setting between two baseline measurements.

**DPC & Interrupts** reads Windows counters for rates and CPU usage. To see individual durations by driver, import an event-level WPA CSV. The live counters alone cannot identify individual driver execution times or causes.

Game analysis reads existing frame-time files and reports the average, 1% low, 0.1% low and occurrences over a selected frame budget. Synthetic measurements apply to their specific test workload and do not promise game FPS.

</details>

<details>
<summary><strong>Windows leaderboards and profiles</strong></summary>

![Leaderboards and profiles in TGF Tuning Pack 5.0](docs/toplisten-5.png)

Choose **System**, **CPU**, **DNS** or **Profiles** and load a time period. Gold, Silver and Bronze mark the top three measured scores. The profile gallery lists the newest submissions first.

- **Use another person's settings** – select a result with shared tweaks and choose **Check profile**. Review the local compatibility checks, then open the selection in the catalog or save it as JSON. Unknown or blocked IDs prevent import. The preview does not apply changes.
- **Share a file offline** – choose a local JSON file under **Profiles** and select **Review locally**. Save a new file containing just the format version, profile name and validated tweak IDs. No information is published.
- **Connection interrupted** – the last results for the same period stay visible in the open window with a timestamp and an offline warning. Refresh them before importing a profile. Publication and removal requests are never replayed automatically. Check **My entries** if the outcome is uncertain.

</details>

<details>
<summary><strong>Requirements, local data and limitations</strong></summary>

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

</details>

All 27 profiles were tested individually on Windows 10 Pro, Windows 11 Pro and Windows 11 Enterprise LTSC. TGF rolled back 487 logged changes; Windows 10 skipped two Windows 11 settings. These tests demonstrate rollback of those profile actions. Whether your own PC becomes faster can be investigated with the **Wirksamkeitstest** (effectiveness test).

**Windows VM checks on main** · Windows 10 Pro, Windows 11 Pro and Windows 11 Enterprise LTSC each passed 55 embedded-window checks and 56 module self-tests. We tested the three adapter modes against virtual Ethernet devices, then read the driver settings and TCP values back after restoring them. A separate offline guest ran the Hyper-V installation and rollback. After restart, all eight inspected components matched their initial states. Physical 10 GbE throughput, multi-adapter failover and RGB hardware still need separate testing.

## Linux & macOS

**DNS on main** · Preview both addresses for five providers, confirm the change and restore the saved settings. Linux requires NetworkManager with DHCP. On macOS, the network service must be uniquely identifiable. Linux DNS changes and rollback ran on isolated networks. The macOS tests used live reads and simulated writes.

The desktop app opens locally in your default browser. **56 Linux settings** cover GNOME, KDE Plasma and power profiles. On macOS, **43 settings** cover Finder, Dock, Spaces, input and more. The screenshot shows a sample GNOME configuration. Available options depend on your system.

![Guided start on Linux with a sample GNOME configuration](docs/desktop-5-en.png)

- **Measure** · Compare CPU, memory, disk and DNS results or analyze two existing frame-time captures.
- **Share** · Publish results or profiles, inspect shared settings and remove your own entries. Each operating system has its own leaderboards.
- **Packages** · Install, upgrade and remove 32 tools through APT or Homebrew. Package operations are outside tweak recovery.

### 32 packages on four targets

**128 verified upgrades.** We installed, upgraded and removed each package on Ubuntu x64, Ubuntu ARM64, Intel Macs and Apple Silicon. For 23 of the 32 Intel Mac checks we used archived Homebrew catalogs. Upgrades include package revisions.

[Versions and VM logs](desktop/vm/versions-5.0.csv) · [Test method (German)](desktop/vm/README.md) · [Linux and macOS guide](desktop/README.md#english)

## Documentation

The detailed documentation is currently in German.

- [Manual](docs/Handbuch.md) – getting started, tools, profiles, rollback and command line
- [Measurement methods](docs/Messverfahren.md) – metrics and test limitations
- [Source review](docs/Quellencheck.md) – context for researched settings
- [WinUtil comparison](docs/WinUtil-Vergleich.md) – feature comparison and differences
- [Changelog](CHANGELOG.md) · [License](LICENSE) · [Project notice](NOTICE)

## Code signing policy

[Build and signing procedure](docs/SignPath.md). A local test signature does not establish a publicly verified publisher identity. The project has no SignPath certificate or approval yet.

## Development

Source code, build scripts and tests are in the repository. Open [config-builder.html](config-builder.html) locally to use the offline configurator. The <code>scripts</code> folder contains scripts for building the launcher and creating a package. See the [manual](docs/Handbuch.md#entwicklung) for requirements and checks.

This project builds on earlier Tuning Packs from The Geek Freaks. It is available under the [GNU GPL](LICENSE), [version 3 or later](NOTICE). The repository includes notices for incorporated components.

## Community

Found a setting that made a measurable difference? Share your profile in the app or post your before-and-after results on [Discord](https://tgf.click/discord). Include your platform and how you measured the change.

**Find the pack useful?** Star the repository to help others discover it. [Report a bug](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Contribute](CONTRIBUTING.md) · [Media kit](docs/README.md)

### GitHub star history

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub star history for TGF Tuning Pack 5.0" width="100%">
  </picture>
</a>

<p align="center"><a href="https://thegeekfreaks.de/tuning-pack/#tgf5-release">The Geek Freaks</a> · <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0">Tuning Pack 5.0</a> · <a href="#downloads">Back to downloads</a></p>
