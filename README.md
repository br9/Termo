<p align="center">
  <img src="docs/icon.png" width="128" alt="Termo icon">
</p>

<h1 align="center">Termo</h1>

<p align="center">
  A native macOS menu bar app for Apple Silicon that shows CPU and GPU
  temperatures, per-core load, fan speeds and power draw, and lets you take
  over fan control.
</p>

<p align="center">
  <a href="#türkçe">Türkçe</a>
</p>

<p align="center">
  <img src="docs/screenshot.png" width="340" alt="Termo panel">
</p>

## Features

- **Menu bar readout:** hottest CPU sensor and CPU load, plus optional fan
  speed and power draw.
- **CPU:** temperature gauge, average, 90-sample history charts, and load
  bars for every core grouped by cluster, each with its own temperatures.
- **GPU and memory:** GPU temperature and utilization, memory in use the
  way Activity Monitor counts it.
- **Fans:** live RPM and target for each fan, shown as "stopped" when
  macOS has switched them off.
- **Fan control:** *System* (macOS decides; the default), *Manual* (a fixed
  RPM within the fan's range) or *Max*.
- **Other sensors:** SoC, SSD, battery and Wi‑Fi temperatures; total system
  power.
- **Displays:** turn individual displays on and off. If the last external
  display is unplugged while the built-in one is off, Termo turns the built-in
  one back on.
- **English and Turkish**, following the language of your Mac.
- Launches at login, refreshes every 1, 2 or 5 seconds, and uses about 0%
  CPU when idle.

## Requirements

- A Mac with Apple Silicon
- macOS 15 Sequoia or later
- Xcode 16 or later, or a Swift 6 toolchain, to build

Termo was developed and checked on an **M5 Pro MacBook Pro**. Other chips
build and run, but some sensors may be missing or grouped differently (see
[Sensor mapping](#sensor-mapping)).

## Build and install

```sh
git clone https://github.com/br9/Termo.git
cd Termo
Scripts/build.sh            # builds build/Termo.app
Scripts/build.sh install    # also copies it to /Applications and launches it
```

The app is signed ad hoc. The first time you open a copy you downloaded or
built elsewhere, Gatekeeper may ask for confirmation: right-click the app,
choose **Open**, then confirm.

Run the unit tests with `swift test`.

## Fan control

Reading sensors needs no special rights. Changing fan speed means writing to
the SMC, which only root can do. Termo keeps that part small and separate:

1. `termo-fan` is a ~50-line helper that accepts only `auto`, `max` and
   `set <rpm>`. The helper clamps every speed to the fan's own minimum and
   maximum.
2. When you click **Enable fan control**, macOS asks for an administrator password once. Termo then installs:
   - the helper at `/Library/PrivilegedHelperTools/local.termo.fan`, owned by
     root;
   - a sudoers rule at `/etc/sudoers.d/termo` that lets your user run only
     that helper without a password. The rule is validated with `visudo`
     before it is installed.
3. **System** mode hands control back to macOS (`F<n>md = 0`), which is the
   state the SMC starts in. Termo switches to it when it launches and when it
   quits. If Termo crashes in another mode, open it again to reset the fans.

A fan that macOS has stopped takes about 3 seconds to spin up after you pick
*Max* or *Manual*. Meanwhile the panel shows the target speed next to the
current one.

**Uninstall:** Settings → *Remove fan helper* returns the fans to
System mode and deletes both files. To do it by hand:

```sh
sudo /Library/PrivilegedHelperTools/local.termo.fan auto
sudo rm /etc/sudoers.d/termo /Library/PrivilegedHelperTools/local.termo.fan
```

> [!WARNING]
> Running fans at a low fixed speed under heavy load lets the chip run
> hotter. Apple Silicon still throttles itself to stay safe. Use manual fan
> control at your own risk.

## Displays

Turning a display off uses `CGSConfigureDisplayEnabled`, a private
CoreGraphics call that a macOS update can change. The last active display
cannot be turned off.

## Sensor mapping

Apple does not document SMC keys. Termo reads every `flt` temperature key
and groups them by prefix. The prefixes were checked on an M5 Pro by putting
load on each core cluster in turn:

| Group | Keys | How it was checked |
| --- | --- | --- |
| Fastest CPU cluster (perflevel 0) | `Tp*` | Rose most under a 4-thread load |
| Second CPU cluster (perflevel 1) | `Tm*` | Rose with an all-core load |
| GPU | `Tg*` | Rose only slightly under CPU load |
| SoC | `Ts*` | Best guess |
| SSD, battery | `TH0x`, `TB0T`–`TB2T` | Match the HID NAND and battery gauge sensors |
| Wi‑Fi | `TW0P` | Best guess from the key name |
| Fans | `F<n>Ac`, `F<n>Tg`, `F<n>Mn`, `F<n>Mx` | Actual, target, min, max RPM |
| System power | `PSTR` | Same order of magnitude as battery voltage × current on battery power, not an exact match |

The kernel numbers cores from the slowest cluster to the fastest. On the
M5 Pro, cores 0–9 are *Performance* and cores 10–14 are *Super*.

Pull requests that add mappings for other chips are welcome. Please include
how you verified them.

## Project layout

```
Package.swift
Sources/
  SMCKit/          SMC access and value coding (library)
  Termo/
    App/           Entry point, menu bar label
    Monitoring/    Sensor sampling, CPU/GPU/memory stats, models
    FanControl/    Talks to the root helper
    Displays/      Lists displays and turns them on or off
    Views/         Dashboard panel and reusable components
  termo-fan/       Root helper for fan writes
Tests/SMCKitTests/ Unit tests for SMC value coding
Resources/         Info.plist, app icon, translations
Scripts/           build.sh, make_icon.swift
```

## License

[MIT](LICENSE)

---

## Türkçe

Termo, Apple Silicon Mac'ler için menü çubuğunda çalışan bir sistem
izleme uygulamasıdır. CPU ve GPU sıcaklıklarını, çekirdek bazlı yükü, fan
hızlarını ve güç tüketimini gösterir. Fanları **Sistem** (varsayılan;
macOS yönetir), **Manuel** (sabit devir) ya da **Maks** modunda
çalıştırabilir.

- Arayüz dili, Mac'in diline göre Türkçe ya da İngilizce olur.
- Ekranlar sekmesinden ekranlar tek tek açılıp kapatılabilir.
- Derlemek ve kurmak için: `Scripts/build.sh install`
- Fan kontrolü için yönetici parolası bir kez istenir. Kurulan yardımcı
  yalnızca `auto`, `max` ve `set <rpm>` komutlarını kabul eder.
- Uygulama açılırken ve kapanırken fanlar her zaman Sistem moduna döner.
- Kaldırmak için: Ayarlar → *Fan yardımcısını kaldır*.

Ayrıntılar yukarıdaki İngilizce bölümde.
