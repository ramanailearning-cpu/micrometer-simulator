# Micrometer Simulator — macOS, Windows, iPhone & Android

A precision metrology simulator supporting **Outside**, **Inside**, and **Depth** micrometers in **Metric** and **Imperial**, with both **Standard** and **Vernier** scales — available as a **native macOS SwiftUI app**, **Windows `.exe` desktop app**, and **offline-installable iPhone / Android / Desktop PWA**.

> **Use Immediately on iPhone, Android, Windows, or Mac:**  
> 👉 **https://ramanailearning-cpu.github.io/micrometer-simulator/**

---

## Supported Instruments (12 Configurations)

| Type | System | Scale | Range | Resolution | Pitch / Divisions |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Outside** | Metric | Standard | `0–25 mm` | `0.01 mm` | `0.50 mm` / 50 div |
| **Outside** | Metric | Vernier | `0–25 mm` | `0.001 mm` | `0.50 mm` / 50 div + 10-line vernier |
| **Outside** | Imperial | Standard | `0–1"` | `0.001"` | `0.025"` (40 TPI) / 25 div |
| **Outside** | Imperial | Vernier | `0–1"` | `0.0001"` | `0.025"` (40 TPI) / 25 div + 10-line vernier |
| **Inside** | Metric | Standard | `25–150 mm` (5 rods) | `0.01 mm` | `0.50 mm` / 50 div |
| **Inside** | Metric | Vernier | `25–150 mm` (5 rods) | `0.001 mm` | `0.50 mm` / 50 div + 10-line vernier |
| **Inside** | Imperial | Standard | `1–6"` (5 rods) | `0.001"` | `0.025"` (40 TPI) / 25 div |
| **Inside** | Imperial | Vernier | `1–6"` (5 rods) | `0.0001"` | `0.025"` (40 TPI) / 25 div + 10-line vernier |
| **Depth** | Metric | Standard | `0–150 mm` (6 rods) | `0.01 mm` | Reversed sleeve, `0.50 mm` / 50 div |
| **Depth** | Metric | Vernier | `0–150 mm` (6 rods) | `0.001 mm` | Reversed sleeve, `0.50 mm` / 50 div + 10-line vernier |
| **Depth** | Imperial | Standard | `0–6"` (6 rods) | `0.001"` | Reversed sleeve, `0.025"` / 25 div |
| **Depth** | Imperial | Vernier | `0–6"` (6 rods) | `0.0001"` | Reversed sleeve, `0.025"` / 25 div + 10-line vernier |

## Features

- **Realistic Interactive Instruments**
  - **Outside Micrometer:** Forged C-frame, carbide anvil & moving spindle in 1:1 lockstep with the thimble, rotating diamond-knurled grip, fluted ratchet stop, and clickable spindle lock nut.
  - **Tubular Inside Micrometer:** Dual spherical carbide measuring tips, interchangeable extension rod set (`Head Only` through `+100 mm` / `+4"`), and live tip-to-tip span guide.
  - **Depth Micrometer:** Precision-ground T-base, interchangeable depth rod set (`0–150 mm` / `0–6"`), authentic **reversed sleeve scale** covered by the thimble as depth increases, and cutaway blind-hole / step blocks.
- **3.5× Optical Scale Loupe:** High-magnification flat view locked onto the sleeve–thimble bevel junction, with optional color-coded alignment guides (`Base + Rod`, `Sleeve Major`, `Sleeve Minor`, `Thimble`, and glowing amber `Vernier ↔ Thimble` bridge).
- **Physical Workpieces & Internal Bores:** Clamp onto gage blocks, steel pins, and spacers, or expand inside cutaway master ring gages and cylinder bores until wall contact.
- **Step-by-Step Breakdown & Live Unit Conversion:** Exact integer-arithmetic scale breakdown + real-time `mm ↔ in` conversion.
- **Interactive Practice Mode:** Practice **Read Scale** (mystery clamped parts & bores with hidden readout) or **Dial Target** with score and streak tracking.

---

## Install on Every Device

### macOS (Native SwiftUI App)
1. Download **`Micrometer-Simulator-1.2.0-arm64.dmg`** from the [Releases](../../releases) page.
2. Open the `.dmg` and drag **Micrometer Simulator.app** into **Applications**.
3. On first launch (ad-hoc signed open-source build), right-click → **Open** (or run `xattr -cr "/Applications/Micrometer Simulator.app"`).

### Windows (Standalone `.exe` Desktop App)
1. Download **`Micrometer-Simulator-Setup-1.2.0-win-x64.exe`** (installer) or **`Micrometer-Simulator-1.2.0-win-x64-portable.exe`** (no-install portable) from the [Releases](../../releases) page.
2. Run the `.exe` *(if Windows SmartScreen prompts for an unsigned open-source app, click **More info → Run anyway**)*.

### iPhone & iPad (Offline Home-Screen App)
1. Open **https://ramanailearning-cpu.github.io/micrometer-simulator/** in **Safari**.
2. Tap the **Share** button (`⬆`) → **Add to Home Screen** → **Add**.
3. Launch from your Home Screen — runs full-screen and **works 100% offline**!

### Android (Offline Installable App)
1. Open **https://ramanailearning-cpu.github.io/micrometer-simulator/** in **Chrome**.
2. Tap **Install** in the top toolbar (or Chrome menu `⋮` → **Install app** / **Add to Home screen**).
3. Runs full-screen like a native app and **works 100% offline**!

---

## Keyboard Shortcuts (macOS & Windows)

| Shortcut | Action |
| :--- | :--- |
| `⌘O` / `⌘I` / `⌘D` (`Ctrl+O/I/D`) | Switch between Outside / Inside / Depth Micrometer |
| `⌘1`–`⌘4` / `Ctrl+1`–`4` | Metric Std / Metric Vernier / Imperial Std / Imperial Vernier |
| `⌥↑` / `⌥↓` (`Alt+↑/↓`) | Step ±1 thimble division (`0.01 mm` / `0.001"`) |
| `⇧⌥↑` / `⇧⌥↓` (`Shift+Alt+↑/↓`) | Step ±1 vernier unit (`0.001 mm` / `0.0001"`) |
| `⌥←` / `⌥→` (`Alt+←/→`) | Step ±1 full revolution (`0.50 mm` / `0.025"`) |
| `⌘L` / `Ctrl+L` | Lock / Unlock spindle |
| `⌘E` / `Ctrl+E` | Hide / Show digital readout |
| `⌘0` / `Ctrl+0` | Zero spindle (or retract inside head to minimum) |

## Building from Source

```bash
# Run native Swift metrology unit tests (macOS)
./scripts/test.sh

# Run JavaScript metrology unit tests (cross-platform)
node tests-js/core.test.js

# Build macOS .app & .dmg installer
./scripts/build_app.sh
./scripts/build_dmg.sh 1.1.0
```

## License

MIT License — see [LICENSE](LICENSE).
