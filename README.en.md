[Deutsch](README.md) · **English** &nbsp; / &nbsp; [Downloads](#downloads) · [Compare](#compare) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.exe"><img alt="Download for Windows" src="https://img.shields.io/badge/Windows_x64-EXE-7944ed?style=for-the-badge"></a>
  <a href="#downloads"><img alt="Linux &amp; macOS" src="https://img.shields.io/badge/Linux_%2B_macOS-ARM64_%2F_x64-393150?style=for-the-badge"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2"><img alt="Release 5.0.2" src="https://img.shields.io/badge/Release-5.0.2-e3651d?style=for-the-badge&amp;logo=github"></a>
</p>

## Which tweaks actually work on your PC?

**How much does a tweak really change?** Run a CPU trial on your machine, spot stutters in a frame time log and pick a DNS resolver using measurements from your own connection.

| 63 tools | 42 profiles | 245 apps | 36 DNS profiles | 25 adapter profiles |
| :---: | :---: | :---: | :---: | :---: |
| One window | 16 guided goals | WinGet catalog | Latency and failures | Matched to the driver |

![Tuning Pack 5 on Windows 11 with hardware details, live CPU load and quick actions](docs/dashboard-502-en.png)

## Downloads

| Platform | Tuning Pack 5.0.2 | Get started |
| --- | --- | --- |
| **Windows 10 & 11** | [**EXE · x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.exe) · [ZIP · x64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.zip) | Run the EXE in a writable folder or extract the entire ZIP and open `TGF5.exe`. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-Linux-arm64.tar.gz) | Extract the archive, keep `tgf5-view` next to `tgf5` and run `./tgf5` without sudo. Requires GTK 3 and WebKitGTK 4.1. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-macOS-amd64.zip) | Extract the ZIP and open the app. |

[Release & checksums](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2) · [Verify your download](docs/SignPath.md#verify-a-download) · [The Geek Freaks](https://thegeekfreaks.de/tuning-pack/)

**Update TGF right inside the app on Windows, Linux and macOS.** If you use 5.0 or 5.0.1, download the app once more. Starting with 5.0.2, **Updates** shows new stable releases. Read what changed and choose **Update now** or **Later**.

TGF verifies the signed manifest and download digest. All six packages have GitHub build attestations. The Windows executable does not yet have an Authenticode signature and the Mac app has no Apple notarization. [Verify your download](docs/SignPath.md#verify-a-download).

## Take Windows for a spin

**🎮 Catch the stutter**

Open two frame time files in Game Analysis. Compare averages, 1% lows and slow frames. Use DPC and interrupt data to look for drivers that merit a closer look.

**⚡ Put a CPU preset on trial**

Pick **Quiet work** or **Short bursts**. TGF measures your original settings, tests the preset, restores your settings and runs a control measurement. See single-thread and multi-thread results, spread and baseline drift before deciding whether to keep the change.

Open up to 24 saved reports with **Compare trials**. Switch between the overall score, single-thread and multi-thread results, then select a row to inspect the raw samples.

![Six CPU profiles with baseline, trial, control, drift and spread on Windows 11 Pro](docs/experiment-502-en.png)

*Is +4.59% a win? The Quiet work trial in our VM had a spread of up to 16.13%. That’s why TGF recommends running it again.*

**🌐 Tune networking for your connection**

Run **UDP**, **DNS over HTTPS** and **DNS over TLS** tests separately. Choose which services receive your queries. Compare response times, p95 and failures in the UDP test. The adapter advisor checks what your driver actually supports before you apply a profile.

**🛠️ Set up Windows without repeating every click**

Pick profiles, apps, Windows features and update settings in the **offline configurator**. Check target compatibility, resolve conflicts and save a JSON plan for your next PC. The Windows catalog has **1,775 entries** including **653 registry actions** available for setup plans. Some entries are guides, alternate IDs or blocked legacy commands.

**🧭 Start simple or go deep**

**Getting started** uses 19 optional questions to match you with 16 guided goals. **Windows actions** gives you 120 actions with 316 variants. Reorder steps or choose one of seven presets in **Windows workflows**. **Limit AI features** groups six separate controls for Notepad, Paint, Edge and the Windows AI service. Each step has its own review. Check recovery details before removing packages or deleting data.

**🔎 Check your hardware**

See your BIOS version, boot mode, TPM status and active power plan. The **BIOS / UEFI** view also tells you which details to check in your graphics driver or firmware.

**🗂️ Find what’s eating your disk space**

Drill into the largest folders on the treemap. Filter by name and file type, compare duplicate candidates by content and export a breakdown without file paths.

## Compare

| Task | **TGF 5.0.2** | [WinUtil](https://github.com/ChrisTitusTech/winutil/tree/26.12.13) | [Winhance](https://winhance.net/docs/) | [Win11Debloat](https://github.com/Raphire/Win11Debloat/tree/2026.12.28-r2) | [Sophia Script](https://github.com/farag2/Sophia-Script-for-Windows/tree/8.2.0) |
| --- | --- | --- | --- | --- | --- |
| Platforms | **Windows, Linux, macOS** | Windows | Windows | Windows | Windows |
| Software | **245 package IDs**, including 222 mapped to Chocolatey | [241 catalog entries](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/applications.json) | [WinGet, Store, Chocolatey, direct downloads](https://winhance.net/docs/features/software-apps/external-apps.html) | App selection and removal | AppX, runtimes and WSL |
| Windows setup | **42 profiles**, 7 workflow presets and an ISO wizard | [4 presets](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/preset.json) and Win11 Creator | Config files, Autounattend and WIMUtil | Presets and custom selections | PowerShell preset and wrapper |
| DNS | **36 DNS profiles**, 17 HTTPS and 13 TLS endpoints | [8 DNS profiles](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/dns.json) | — | — | DNS over HTTPS |
| CPU trials | **Baseline → preset → restore → control run** | — | — | — | — |
| Stutter analysis | Compare **two frame time recordings** and their 1% lows | — | — | — | — |
| Benchmark profiles | **Get a leaderboard profile, review it locally and share your own** | — | — | — | — |

**As of January 1, 2027.** This table compares documented features. A dash means the linked version does not describe that workflow. TGF counts refer to the Windows edition. [Sources, details and more tools](docs/Tuner-Vergleich.md#english) · [WinUtil in detail](docs/WinUtil-Vergleich.md) · [Measurement methods](docs/Messverfahren.md) · [Windows guide](docs/Handbuch.md)

## Linux & macOS

Dedicated app windows and platform-specific controls. Choose from **56 Linux** or **43 macOS** settings, measure CPU, memory, storage and DNS, and use profiles, leaderboards and **32 packages** via APT or Homebrew. [Desktop guide](desktop/README.md#english)

## Community

**Got a setup worth sharing?** Publish a measurement with a profile, or get the selection behind a leaderboard entry. You choose what goes online. Review someone else’s profile against your own hardware first. Scores are self-reported.

[⭐ Star the project](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers) · [Report a bug](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Contribute](CONTRIBUTING.md) · [Changelog](CHANGELOG.md) · [Code signing policy](docs/SignPath.md)

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2"><img alt="Downloads" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub stars over time" width="100%">
  </picture>
</a>
