<p align="center">
  <img src="docs/screenshots/icon/lens-app-icon-1024.png" alt="Lens app icon" width="128" height="128">
</p>

<h1 align="center">Lens</h1>

<p align="center">
  A small, keyboard-first window manager for macOS.<br>
  Snap any window to a half, corner or third of the screen without touching the mouse.
</p>

<p align="center">
  <a href="https://github.com/lecter255/Lens/actions/workflows/ci.yml"><img src="https://github.com/lecter255/Lens/actions/workflows/ci.yml/badge.svg?branch=master&event=push" alt="CI"></a>
  <a href="https://github.com/lecter255/Lens/releases/latest"><img src="https://img.shields.io/github/v/release/lecter255/Lens?label=release" alt="Latest release"></a>
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/macOS-11%2B-lightgrey" alt="macOS 11 or later">
</p>

> **Early release.** Lens is young (v0.4) and is built and tested in CI, but has had little use on real Macs so far. Please [report anything odd](https://github.com/lecter255/Lens/issues/new/choose).

## Features

1. **Keyboard shortcuts for every layout**: halves, quarters (corners), thirds, center, fill screen, larger and smaller, and moving a window to another display.
2. **Grow and shrink while you hold the keys**: snap to the left half, keep holding ⌥⌘ and press → or ← to step through ¼, ⅓, ½, ⅔ and ¾ of the screen.
3. **Undo and redo** any window move.
4. **Workspaces**: save where all your windows are, then put every one back with one shortcut, for example after plugging in a display. Three slots, named in Settings > Workspaces.
5. **More sizes**: Left 60%, Right 40%, Center 70% and a Reading column, plus three custom sizes you set yourself in Settings.
6. **Gaps between windows**, from none to 24 points, set in Settings > General.
7. **A layout panel in the menu bar**: a grid of layouts for the front window, with each one's shortcut shown under it. Open it with ⌃⌥⌘Space, move around with the arrow keys, type to filter and press Return.
8. **A grid overlay**: press ⌃⌥⌘G, then two letter keys to span the front window across that part of a 4 × 3 grid. Tab shows every shortcut on one sheet.
9. **Move focus between windows**: Ctrl+Shift+arrow (⌃⇧←→↑↓) jumps to the nearest window in that direction.
10. **Snap HUD**: a small overlay that names the layout and size after each move. It never takes focus, and you can turn it off.
11. **A settings window with a picture of each layout**: rebind any shortcut, choose which sizes a held-key resize steps through, and pick Mac (⌃⌥⌘) or PC (Ctrl, Alt, Win) key labels.
12. **Light and dark appearance**, following the system or forced either way.
13. **Updates in one click**: Lens can tell you when a new version is out and install it from the menu bar panel, keeping your settings and Accessibility access.
14. **Private by design**: no account and no analytics. The only network request is an optional update check you turn on yourself. See [Privacy](#privacy).

## Screenshots

<p align="center">
  <img src="docs/screenshots/app/corners.png" alt="Four windows snapped into the four corners of the screen with Lens" width="800">
</p>

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/app/menu-bar-panel.png" alt="The Lens menu bar panel with a grid of layouts and their shortcuts" width="380"><br>Menu bar panel</td>
    <td align="center"><img src="docs/screenshots/app/settings-layouts.png" alt="Lens Settings, Layouts tab, with a card and shortcut for each layout" width="420"><br>Settings: every layout and its shortcut</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/app/snap-hud-closeup.png" alt="The snap HUD reading Right Half, one half" width="380"><br>Snap HUD after a move</td>
    <td align="center"><img src="docs/screenshots/app/tour-3-corner.png" alt="The welcome tour step Now try a corner" width="420"><br>First-run tour</td>
  </tr>
</table>

More screenshots, plus the design mockups explored before Lens was built, are in [docs/screenshots](docs/screenshots/README.md).

## Install

Paste this into Terminal:

```
curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash
```

The [install script](scripts/install.sh) downloads the latest release from this repository's [Releases](https://github.com/lecter255/Lens/releases), puts `Lens.app` in your Applications folder and opens it. Feel free to read the script before you run it; it is short.

To update, click **Update** when the menu bar panel says a new version is available (from Lens 0.4 on, if you turned on update checks), use **Check for Updates** in Settings > General, or run the same command again.

To install by hand instead, download `Lens.zip` from the [latest release](https://github.com/lecter255/Lens/releases/latest), unzip it and drag `Lens.app` to Applications. Each release also publishes a `.sha256` checksum.

### Give Lens Accessibility access

Lens moves windows through the macOS Accessibility API, so it needs your permission once. The first-run tour walks you through it, or do it yourself:

1. Open **System Settings > Privacy & Security > Accessibility** (on macOS 12 and earlier, **System Preferences > Security & Privacy > Privacy > Accessibility**).
2. Turn on **Lens**.

From Lens 0.2 on, releases are signed with Lens's own certificate, so the permission carries over when you update. The one exception is the first update from 0.1.x, which needs it turned on once more.

If Lens is already on in that list but shortcuts do nothing, select Lens, remove it with the **−** button, and turn it on again.

### Why macOS may warn you: Lens is not signed by Apple

Lens is free and is not signed with an Apple Developer ID or notarized by Apple, because that requires a paid Apple developer membership. Each release is built from this repository's source by the public [Release workflow](.github/workflows/release.yml) on GitHub Actions, and you can build it yourself (see [Build from source](#build-from-source)).

1. **Installed with the Terminal command**: the script clears the download quarantine flag, so Lens opens without a Gatekeeper prompt.
2. **Downloaded with a browser**: macOS will say it can't verify the app. On macOS 14 and earlier, right-click `Lens.app`, choose **Open**, then **Open** again. On macOS 15 and later, try to open it once, then go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

Only do this for a copy you downloaded from this repository's [Releases page](https://github.com/lecter255/Lens/releases).

## Keyboard shortcuts

All shortcuts can be changed or cleared in **Settings > Layouts**.

| Action | Shortcut |
|---|---|
| Left half | ⌥⌘← |
| Right half | ⌥⌘→ |
| Top half | ⌥⌘↑ |
| Bottom half | ⌥⌘↓ |
| Center top (top half, centered) | ⌃⌘↑ |
| Center bottom (bottom half, centered) | ⌃⌘↓ |
| Upper left quarter | ⌃⌘← |
| Lower left quarter | ⌃⇧⌘← |
| Upper right quarter | ⌃⌘→ |
| Lower right quarter | ⌃⇧⌘→ |
| Center (keeps the window's size) | ⌥⌘C |
| Fill screen | ⌥⌘F |
| Next third | ⌃⌥→ |
| Previous third | ⌃⌥← |
| Larger | ⌃⌥⇧→ |
| Smaller | ⌃⌥⇧← |
| Next display | ⌃⌥⌘→ |
| Previous display | ⌃⌥⌘← |
| Undo last move | ⌥⌘Z |
| Redo last move | ⌥⇧⌘Z |
| Left 60% | ⌃⌥⌘6 |
| Right 40% | ⌃⌥⌘4 |
| Center 70% (70% wide, 80% tall) | ⌃⌥⌘C |
| Reading column (middle half, full height) | ⌃⌥⌘R |
| Custom 1, 2 and 3 | none (set in Settings) |
| Show the layout panel | ⌃⌥⌘Space |
| Restore workspace 1, 2, 3 | ⌃⌥⌘1, ⌃⌥⌘2, ⌃⌥⌘3 |
| Save workspace 1, 2, 3 | ⌃⌥⇧⌘1, ⌃⌥⇧⌘2, ⌃⌥⇧⌘3 |
| Grid overlay and shortcut sheet | ⌃⌥⌘G |
| Focus the window to the left, right, above or below | ⌃⇧←, ⌃⇧→, ⌃⇧↑, ⌃⇧↓ |

⌘ is Command, ⌥ is Option (Alt), ⌃ is Control and ⇧ is Shift.

**Growing and shrinking.** After a half or a corner shortcut, keep holding its modifier keys. For the left half, → makes the window wider and ← narrower, through ¼, ⅓, ½, ⅔ and ¾ of the screen, stopping at either end. The right half works the other way round, and the top and bottom halves use ↑ and ↓. Corners change their width the same way and keep half the screen's height. Let go of the modifiers to finish; the next press starts again at ½. You can choose which sizes are included in Settings.

**Center top and center bottom** put the window in the top or bottom half of the screen, centered left to right. Keep holding ⌃⌘ and press ← to make it narrower or → to make it wider, through ¼, ⅓, ½, ⅔, ¾ and the full width, growing from both sides. Press ↑ or ↓ while still holding to switch between top and bottom at the same width. Once you let go, ⌃⌘← and ⌃⌘→ are the top corners again. By default they start at the last width you used; Settings > Layouts can make them always start at ⅓, ½ or ⅔.

**Larger and smaller** keep the window touching any screen edges it already touches.

## Troubleshooting

1. **A window doesn't end up exactly the size I asked for.** Apps can set a minimum or maximum size for their windows, and Lens respects it. For example, a window with a minimum width of 1,600 pixels can't fill half of a 2,880-pixel-wide display.
2. **Terminal windows jump around a little.** Terminal and iTerm2 only allow sizes that fit whole rows and columns, so Lens tries slightly smaller sizes until one fits, then centers the window in the target area.
3. **Some apps can't be moved at all.** A few apps don't build their windows in a way the Accessibility API can control. Lens can't move those.
4. **Nothing happens when I press a shortcut.** Check Accessibility access (see above), and check that another app isn't already using the same shortcut. Settings warns you when a shortcut clashes with a macOS one.
5. **Shortcuts clash with another window manager.** Quit any other window manager before using Lens, or both will try to handle the same keys.
6. **Updating from 0.2.0 or earlier?** Lens now keeps its shortcuts and workspaces in `~/Library/Application Support/Lens/`. The first launch after updating copies your existing ones there once, so nothing needs redoing.

## Build from source

You need a Mac with a recent Xcode. Lens has no third-party dependencies.

```
git clone https://github.com/lecter255/Lens.git
cd Lens
open Lens.xcodeproj    # then press ⌘R
```

Run the tests from the command line:

```
xcodebuild -project Lens.xcodeproj -scheme Lens -destination 'platform=macOS' test
```

The window layout math lives in `LensCore/`, a Swift package with no macOS dependencies, so it can also be tested on Linux with `swift test --package-path LensCore`. The app's sources are in `Lens/` and its tests in `LensTests/`.

The bundle identifier dates from Lens's earliest builds and stays as it is: macOS ties the Accessibility permission to it, so changing it would make everyone grant access again. A development build gets a new ad-hoc signature each time, so you may have to remove and re-add it in the Accessibility settings after rebuilding.

New releases are made by running the [Release workflow](.github/workflows/release.yml) from the Actions tab, or by pushing a tag such as `v0.2.0`.

## Privacy

Lens collects nothing. It has no analytics, no crash reporting and no accounts. The first time you open the menu bar panel, Lens asks whether it may check for updates automatically. Only if you say yes (or turn on **Check for updates automatically** in Settings > General, or press **Check for Updates**) does it fetch one small file, `latest.json`, from this repository's GitHub Releases. With automatic checks on, it does that when it starts and each time you open the panel. That request sends nothing about you or your Mac beyond your IP address, which every web request carries. If you click **Update**, Lens downloads the new release from the same place. Otherwise the app makes no network connections. It reads the position and size of the window you are moving, through the Accessibility API, only when you use a shortcut or the menu bar panel. Your shortcuts and settings are stored only on your Mac, in `~/Library/Application Support/Lens/` and in Lens's preferences.

The install script downloads Lens from GitHub, so GitHub sees that request like any download; see [GitHub's privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement). More detail is in [PRIVACY.md](PRIVACY.md).

## Contributing

Bug reports, ideas and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). To report a security problem privately, see [SECURITY.md](SECURITY.md).

## Credits

1. Lens is made by [Derek](https://github.com/lecter255).
2. Lens is inspired by [Spectacle](https://github.com/eczarny/spectacle) by [Eric Czarny](https://github.com/eczarny), whose MIT copyright notice is kept in [LICENSE.md](LICENSE.md).
3. **The community translators** behind the Finnish, French, Italian, Portuguese and Spanish localizations.

## Disclaimer

Lens is an independent project. It is **not affiliated with, endorsed by or supported by** any other project or its authors, and is unrelated to any other product called "Lens".

Lens is provided **"as is", without warranty of any kind**, as set out in the [MIT License](LICENSE.md). It changes the size and position of other apps' windows; use it at your own risk.

macOS, Mac and other Apple marks are trademarks of Apple Inc. Other names are the property of their owners and are used only to identify them.

## License

Lens is released under the [MIT License](LICENSE.md). Copyright (c) 2026 Derek and the Lens contributors; earlier copyright notices are kept in [LICENSE.md](LICENSE.md).
