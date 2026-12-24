<p align="center"><img src="docs/icon.png" width="128" alt=""></p>
<h1 align="center">Gimbal</h1>
<p align="center">One launcher, ten small apps. Add the ones you like. What you do not add uses nothing.</p>
<p align="center"><img src="docs/apps.jpg" width="820" alt="The launcher with all apps"></p>

## Download

| | |
|---|---|
| **Mac** (macOS 13 or later, Intel and Apple chips) | [Newest installer](https://github.com/apple-Intelligencefan/Gimbal/releases/latest) → `Gimbal-…-Mac.pkg` |
| **Windows** (10 or 11) | [Newest installer](https://github.com/apple-Intelligencefan/Gimbal/releases/latest) → `Gimbal-…-Windows.exe` |

Gimbal is free, and it is not signed with a paid certificate. So your computer asks once if you trust it:

- **Mac:** open the `.pkg`. macOS says it cannot check it: click **Done**. Then open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
- **Windows:** open the `.exe`. If a blue window shows up, click **More info → Run anyway**.

Only do that for a file that came from this page. Every release is built by GitHub from the code you see here, and the SHA-256 is next to it.

## The Apps

| App | What it does | Mac | Windows |
|---|---|---|---|
| **Trackpad** | Hold one key: the edges become sliders for volume, brightness and more, the top becomes buttons, and you can draw shapes that do something | ✓ | ✓ |
| **Dock** | A glass Dock with live widgets beside your apps | ✓ | ✓ |
| **Notch** | A pill at the top of the screen with music, a timer, files and more | ✓ | ✓ |
| **Desktop Widgets** | Live glass cards wherever you put them, also for how much Claude you used | ✓ | ✓ |
| **Windows** | Puts windows into place with a shortcut | ✓ | ✓ |
| **Clipboard** | Everything you copied, searchable | ✓ | ✓ |
| **Wallpapers** | Drawn by Gimbal itself, sharp on every screen | ✓ | ✓ |
| **Menu Bar** | Small live figures in the menu bar | ✓ | |
| **Files** | A fast file browser with two panes and a command list | ✓ | |
| **Cargo** | Says what every file on your Mac is for, cleans up fast, and packs what Claude made for a new Mac | ✓ | |

Every app has its own tab with its own settings, and its own switch.

<p align="center"><img src="docs/widgets.jpg" width="820" alt="Desktop widgets"></p>
<p align="center"><img src="docs/notch.jpg" width="560" alt="The open notch with a timer"></p>

<p align="center"><img src="docs/windows.jpg" width="640" alt="The Dock, notch and widgets on Windows 11"></p>

### Cargo

Hold ⌘ and press on a row, and the choice glides down slowly by itself until you let go. You set the speed. Nothing goes away before you saw the list, and everything goes to the Trash.

<p align="center"><img src="docs/cargo.jpg" width="820" alt="Cargo: every file explained"></p>
<p align="center"><img src="docs/glide.jpg" width="820" alt="Cargo: choosing files with a slow glide"></p>

## Good To Know

- **Trackpad on Windows** needs a precision trackpad, which almost every laptop since 2015 has. Without one it works with a mouse.
- **Trackpad and brightness on a Mac** use private parts of macOS, because there are no public ones. A macOS update can break them.
- **Permission:** the trackpad app watches for one key. On a Mac that needs Accessibility, and macOS asks for it again after an update, because there is no paid certificate.
- **Private:** Gimbal has no account and sends nothing about you. It looks at this page for a new version, and the ping widget pings the address you choose. Switch updates off under About.
- **Cargo** only ever moves things to the Trash. Keys and logins stay out of a pack unless you ask for them.

## Build It Yourself

```text
Mac:      cd mac && ./build.sh --public you/Gimbal       (needs Apple's Command Line Tools)
Windows:  cd windows && dotnet build -c Release          (needs the .NET SDK)
```

The Mac version is Swift, the Windows version is C#. Neither uses packages from others while it runs. More in [mac/README.md](mac/README.md).

## Credits

Own code, name, look, icon and texts, written together with [Claude](https://claude.com/claude-code). The idea of sliders on the edges of a trackpad was inspired by the apps of ZincWolf. Gimbal is not connected to them.

[MIT license](LICENSE)
