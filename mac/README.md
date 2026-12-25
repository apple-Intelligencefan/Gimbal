# Gimbal For Mac

Swift, without packages from others. Every part is its own process, so it only uses memory while you use it.

- `Agent/` the background app: the key, the trackpad, sliders, buttons and shapes
- `Settings/` the launcher, with a tab for each app and Test Mode
- `Parts/` Dock, notch, desktop widgets, menu bar, windows, clipboard and wallpapers
- `Files/` the file browser, `Cargo/` cleaning up and moving to a new Mac, `CargoDoor/` its small app in Applications
- `Shared/` settings, keys, the shape recognizer, the trackpad reader; `Look/` colors, glass and dots
- `tests/` `main.swift` runs before every build, the other tests run on any computer
- `packaging/` the installer and auto update, `art/` the scripts that draw the icons

## Build

The [license](../LICENSE) allows an unchanged copy for your own use.

Needs a Mac with Apple's Command Line Tools.

- `./build.sh` makes an installer in `dist/` for your own Mac
- `./build.sh --public owner/Gimbal` makes the one for GitHub, for Intel and Apple chips

## Good To Know

- Asleep, one listener for modifier keys is all that runs. The trackpad is only read while the key is down.
- The trackpad and brightness use private macOS frameworks. No public ones exist for this, so a macOS update can break them.
- A build for your own Mac is signed with a certificate it makes there, so macOS keeps the Accessibility permission after an
  update. A build from GitHub has no certificate, so macOS asks again.
- A new switch needs a row on its page and a step in `Shared/TestPlan.swift`, or the build stops.
- Settings: `~/Library/Application Support/Gimbal/config.json`
- Remove it: quit Gimbal, then put `/Applications/Gimbal.app` and that folder in the Trash.
