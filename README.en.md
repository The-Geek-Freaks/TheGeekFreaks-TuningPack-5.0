[Deutsch](README.md) · **English** &nbsp; / &nbsp; [Downloads](#downloads) · [Compare](#compare) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.exe"><img alt="Download for Windows" src="https://img.shields.io/badge/Windows_x64-EXE-7944ed?style=for-the-badge"></a>
  <a href="#downloads"><img alt="Linux &amp; macOS" src="https://img.shields.io/badge/Linux_%2B_macOS-ARM64_%2F_x64-393150?style=for-the-badge"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1"><img alt="Release 5.0.1" src="https://img.shields.io/badge/Release-5.0.1-e3651d?style=for-the-badge&amp;logo=github"></a>
</p>

## Which tweaks actually work on your PC?

**Put them to the test.** Compare any of six CPU presets against your own settings, track down stutters in frame time recordings and find out which DNS resolver responds quickly and reliably on **your** connection.

| 58 tools | 38 profiles | 245 apps | 31 DNS profiles | 25 adapter profiles |
| :---: | :---: | :---: | :---: | :---: |
| In one window | From beginner to studio | Via WinGet | With failure rates | Matched to drivers and chips |

![Tuning Pack 5 on Windows 11 with hardware details, live CPU load and quick actions](docs/dashboard-501-en.png)

## Downloads

| Platform | Tuning Pack 5.0.1 | Get started |
| --- | --- | --- |
| **Windows 10 & 11** | [**EXE · x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.exe) · [ZIP · x64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.zip) | Run the EXE in a writable folder or extract the entire ZIP and open `TGF5.exe`. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-Linux-arm64.tar.gz) | Extract the archive, keep `tgf5-view` next to `tgf5` and run `./tgf5` without sudo. Requires GTK 3 and WebKitGTK 4.1. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-macOS-amd64.zip) | Extract the ZIP and open the app. |

[Release & checksums](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1) · [Verify your download](docs/SignPath.md#verify-a-download) · [The Geek Freaks](https://thegeekfreaks.de/tuning-pack/)

The Windows executables are unsigned. The Mac app has not been notarized by Apple. All six packages have GitHub build attestations. Verify your download and back up important data before making changes.

## Take Windows for a spin

**🎮 Catch the stutter**

Open two frame time files in Game Analysis. Compare averages, 1% lows and slow frames. Use DPC and interrupt data to look for drivers that merit a closer look.

**⚡ Put a CPU preset on trial**

Pick **Quiet work** or **Short bursts**. TGF measures your original settings, tests the preset, restores your settings and runs a control measurement. See single-thread and multi-thread results, spread and baseline drift before deciding whether to keep the change.

![A real Windows 11 VM run with baseline, test and control measurements and verified restoration](docs/experiment-501-en.png)

*Example from a test VM. The score changed by +2.01%, but the sample ranges overlapped. TGF reported no clear advantage.*

**🌐 Tune networking for your connection**

Compare DNS response times, p95 and failures. Review recommendations for your adapter and see what your driver actually supports. You can run encrypted DNS tests separately.

**🛠️ Set up Windows without repeating every click**

Use the **offline configurator** to combine profiles, apps, Windows features and updates. Choose your target, check conflicts and bring a JSON plan to the next PC. The editor runs inside TGF. The Windows catalog has 1,741 entries, including 619 registry actions available for setup plans. It also includes guides, alternate IDs and blocked legacy commands.

**🧭 Start simple or go deep**

**Getting started** offers 19 optional questions and 16 beginner goals. Explore 120 WinUtil actions with 316 variants, ISO preparation, app permissions and change history. Review each action’s recovery options first. Package removals and deleted data may be irreversible.

## Compare

| Familiar tool and task | What you can do in TGF |
| --- | --- |
| [WinUtil](https://winutil.christitus.com/) · Windows setup | Build an installation plan, check it on the target machine and benchmark the resulting setup. |
| [ParkControl](https://bitsum.com/parkcontrol/) · CPU core parking | Compare minimum active cores, boost and energy preference in a single test series. Keep AC and battery settings separate. |
| [PowerToys Awake](https://learn.microsoft.com/windows/powertoys/awake) · Stay awake | Set a countdown with or without the display. Switch between two power plans based on idle time. |
| [O&O ShutUp10](https://manuals.oo-software.com/ooshutup10/en/docs/features/categories/app-privacy/) · App privacy | Review 25 Windows app policies individually. The usage advisor flags possible conflicts with voice chat or recording. |
| [Glary Utilities](https://www.glarysoft.com/kb/startup-manager/) · Startup management | Mark a change and compare two groups of boots, including reported driver and service delays. |
| [WizTree](https://diskanalyzer.com/guide) · Disk space | Find large files and compare same-size candidates using SHA-256. Count hard links once and see which program has a file open. |

[Features and test limits](docs/Tuner-Vergleich.md#english) · [Measurement methods](docs/Messverfahren.md) · [WinUtil details](docs/WinUtil-Vergleich.md) · [Windows guide](docs/Handbuch.md)

## Linux & macOS

Dedicated app windows and platform-specific controls. Choose from **56 Linux** or **43 macOS** settings, measure CPU, memory, storage and DNS, and use profiles, leaderboards and **32 packages** via APT or Homebrew. [Desktop guide](desktop/README.md#english)

## Community

**Got a setup worth sharing?** Publish a measurement with a profile, or get the selection behind a leaderboard entry. You choose what goes online. Review someone else’s profile against your own hardware first. Scores are self-reported.

[⭐ Star the project](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers) · [Report a bug](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Contribute](CONTRIBUTING.md) · [Changelog](CHANGELOG.md) · [Code signing policy](docs/SignPath.md)

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1"><img alt="Downloads" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub stars over time" width="100%">
  </picture>
</a>
