# Micrometer Simulator for macOS

A native macOS SwiftUI precision metrology simulator supporting **Outside** and **Inside** micrometers in **Metric** and **Imperial**, with both **Standard** and **Vernier** scales.

## Supported Instruments (8 Configurations)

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

## Features

- **Realistic Interactive Instruments**
  - **Outside Micrometer:** Forged C-frame, carbide anvil & moving spindle in 1:1 mechanical lockstep with the thimble, rotating diamond-knurled grip, fluted ratchet stop, and clickable spindle lock nut.
  - **Tubular Inside Micrometer:** Dual spherical carbide measuring tips, interchangeable extension rod set (`Head Only` through `+100 mm` / `+4"`), and live tip-to-tip span guide.
- **3.5× Optical Scale Loupe:** Flat-projected magnified view locked onto the sleeve–thimble bevel junction, making boundary readings (`4.99 mm` vs `5.00 mm`) and vernier line collinearity crystal clear, with toggleable color-coded alignment guides.
- **Physical Workpieces & Internal Bores:**
  - Insert gage blocks, steel pins, spacers, or cutaway internal bore / master ring gages.
  - Outside parts stop the spindle on closing contact (`RATCHET CONTACT`); internal bores stop the inside micrometer on outward expansion (`BORE WALL CONTACT`).
- **Step-by-Step Scale Breakdown & Live Unit Conversion:** Breaks down Base Head + Extension Rod, Sleeve Major, Sleeve Minor, Thimble, and Vernier lines using exact integer arithmetic, with real-time `mm ↔ in` conversion.
- **Interactive Practice / Quiz Mode:** Practice **Read Scale** (mystery clamped parts & bores with digital readout hidden) or **Dial Target** with score and streak tracking.
- **Direct Tactile Control:** Drag vertically or scroll with mouse wheel / two-finger trackpad scroll over the instrument or loupe; hold `Shift` for ultra-fine vernier micro-stepping.

## Installation

1. Download **`Micrometer-Simulator-1.0.0-arm64.dmg`** from the [Releases](../../releases) page.
2. Open the `.dmg` and drag **Micrometer Simulator.app** into your **Applications** folder.
3. Because this free open-source release is ad-hoc signed (not Apple-notarized), macOS may warn on first launch. To open it:
   - **Option A:** Right-click (or Control-click) `Micrometer Simulator.app` in Applications → click **Open** → click **Open** again (or go to *System Settings → Privacy & Security → Open Anyway*).
   - **Option B:** Run in Terminal:
     ```bash
     xattr -cr "/Applications/Micrometer Simulator.app"
     ```

**Requirements:** macOS 14.0 (Sonoma) or later.

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘O` / `⌘I` | Switch between Outside / Inside Micrometer |
| `⌘1` / `⌘2` | Metric Standard / Metric Vernier |
| `⌘3` / `⌘4` | Imperial Standard / Imperial Vernier |
| `⌥↑` / `⌥↓` | Step ±1 thimble division (`0.01 mm` / `0.001"`) |
| `⇧⌥↑` / `⇧⌥↓` | Step ±1 vernier unit (`0.001 mm` / `0.0001"`) |
| `⌥←` / `⌥→` | Step ±1 full revolution (`0.50 mm` / `0.025"`) |
| `⌘L` | Lock / Unlock spindle |
| `⌘E` | Hide / Show digital readout (self-test mode) |
| `⌘0` | Zero spindle (or retract inside head to minimum) |

## Building from Source

```bash
# Run metrology unit tests
./scripts/test.sh

# Build Micrometer Simulator.app
./scripts/build_app.sh

# Build distributable .dmg installer + SHA256SUMS.txt
./scripts/build_dmg.sh
```

## License

MIT License — see [LICENSE](LICENSE).
