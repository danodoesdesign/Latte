<p align="center">
  <a href="docs/hero.gif">
    <picture>
      <source media="(prefers-reduced-motion: no-preference)" srcset="docs/hero.gif">
      <img src="docs/hero.png" width="100%" alt="Simulated brightness drag on an Espresso 17 Pro. The lower indicator follows the knob directly for this demonstration.">
    </picture>
  </a>
</p>

# Latte

Latte controls the brightness, rotation and position of an Espresso display from the Mac menu bar.

## Features

- Adjust brightness directly or match the Mac display over a range you choose.
- Rotate the screen manually or let the orientation sensor follow the panel.
- Place the panel beside your other displays and remember a layout for each rotation.

## Run it yourself

Use an Apple silicon Mac with macOS 26 or later and Xcode 26 or later. Connect the Espresso directly over USB-C with DisplayPort Alt Mode.

```sh
sh scripts/build-local.sh
open build/Latte.app
```

Open the menu to adjust the display. Global shortcuts need Accessibility access. Brightness and rotation rely on undocumented macOS interfaces that can change between system versions.

## Local development

Open `Package.swift` in Xcode or use Swift 6.2 or later. The build includes `EspressoRotationHelper`. Brightness matching starts with the full range. Adjust the endpoints or calibrate the display to set your own range. The tests below run without a display.

```sh
swift build
swift test --filter 'BrightnessRangeTests|DDCProtocolTests|DisplayLayoutTests|AutoRotationPolicyTests'
```

[MIT licence](LICENSE)
