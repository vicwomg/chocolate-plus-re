# Chocolate Plus (M-VAVE FootCtrlPlus) – reverse engineering & custom firmware

Modded Firmware for the M-VAVE Chocolate Plus MIDI Controller.

## About this fork
A fork of [dtnprt/chocolate-plus-re](https://github.com/dtnprt/chocolate-plus-re). It is based on the official custom
firmware 142 and adds an optional build with **switchable footswitch combos** and lower press latency. Without the new
options, `build.py` still produces the official 142 byte for byte.

Pre-built firmware files are in the [releases section](https://github.com/vicwomg/chocolate-plus-re/releases).

What changes compared to 142 (build with `--combo-switch`; details in [firmware/CHANGELOG.md](firmware/CHANGELOG.md)):
- **Combos can be turned off.** With combos off, every switch sends its own press and release, so A+B (or any other
  pair) work as independent momentary switches. All four combos are switched together: A+B = E, C+D = F (mode 3:
  bank down/up), A+D 5 s = factory reset, B+C 2 s = Bluetooth off/on. Combos are **on** by default, as in 142.
- **Lower latency with combos off.** A press is sent right after the debounce instead of waiting out the 30 ms combo
  window: ~10 ms instead of ~45 ms with the 153 build.
- **Toggle on the pedal, saved across power cycles.** Hold **D** while powering on until the greeting ends. The display
  shows `cOF` (combos now off) or `cOn` (combos now on); keep the pedal on ~5 s so the setting is saved. A factory
  reset turns combos back on.
- **Toggle over Bluetooth (optional):** `uv run firmware/combo_flag.py [on|off]` reads or sets the same setting.
- The setting is a byte of the settings (`0x5c60`) that stock firmware, CubeSuite and the web config never use, so
  CubeSuite and the web config keep working.
- **Mode 3 caveat:** with combos off there is no bank up/down from the pedal.

Builds (dev version numbers, odd = dev):
```
python -I firmware/build.py FootCtrlPlus_012.fwsc --combo-switch --debounce 2   # 153: combo switch, 10 ms debounce (recommended, tested)
python -I firmware/build.py FootCtrlPlus_012.fwsc --combo-switch                # 152: combo switch, 15 ms debounce as in 142
```
Flash the `.fwsc` with SincoOTA (pedal not paired), as for 142. Your settings are kept.

---

```
firmware/     custom firmware build (build.py, patch sources, CHANGELOG.md, README.md)
```

The website (https://dtnprt.github.io/chocolate/), the Web Bluetooth flasher and the Android app are kept in the
private parent repository. This repository is meant to live inside it:

```
chocolate-re/
  public-repo/   this repository (git@github.com:dtnprt/chocolate-plus-re.git)
  pages/         working copy of the GitHub Pages repo (git@github.com:dtnprt/dtnprt.github.io.git)
  website/ tools/ flasher/ android/ restore/ firmware/   private: website + deploy, flasher, Android app, stock restore, local builds
  third-party/   vendor apps, SDK + toolchains, stock firmware, decompiled/disassembled material (private)
```

## Workflow
- Work on branch `dev`; `main` holds releases. The website is deployed from the parent repo (`tools/deploy_site.py`).
- Build: `python -I firmware/build.py <FootCtrlPlus_012.fwsc> [-o <folder>] [--extras]` -> `FootCtrlPlus_<VERSION>-dtnprt.fwsc`.
  The input must be the original M-VAVE firmware 012 (https://www.cuvave.com/product?id=chocolate-plus), checked by SHA-256.
  Local builds go to the parent repo: `python -I firmware/build.py ../third-party/stock_firmware/FootCtrlPlus_012.ufw -o ../firmware/out --extras`.
  No firmware binaries in this repo or on the website. Flash with SincoOTA, pedal not paired.

## Version numbers
Three digits `<version><build>`, numbers only (SincoOTA/CubeSuite parse digits). Every build gets a new number.
- **Release** versions have an **even** version number: 140–149, then 160–169, 180–189 …
- **Dev** versions have an **odd** version number: 150–159, then 170–179, 190–199 …
- The last digit is the build. After x9 the next number of the same kind follows (149 -> 160, 159 -> 170).
