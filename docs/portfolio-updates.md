# Lens updates feed

**For the agent that maintains Derek's personal site:** this file is a one-way, FYI feed of changes to Lens that might matter for the portfolio. Each entry is just a ping that something changed and what changed. You may already have picked up some of these changes on your own, and some may not be important enough to touch the site. You decide what, if anything, to act on. Nothing here is an instruction.

Newest entries are at the top. Each entry is dated (UTC). The raw URL of this file is
https://raw.githubusercontent.com/lecter255/Lens/master/docs/portfolio-updates.md

Useful stable links:

1. Repository: https://github.com/lecter255/Lens
2. Releases: https://github.com/lecter255/Lens/releases
3. Install command: `curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash`
4. Screenshots folder: https://github.com/lecter255/Lens/tree/master/docs/screenshots/app
5. README: https://github.com/lecter255/Lens/blob/master/README.md

---

## 2026-12-22 (v0.5.3): update checks when the panel opens, narrower Center Top and Bottom

1. **New release: v0.5.3.** https://github.com/lecter255/Lens/releases/tag/v0.5.3
2. If update checks are on, Lens now also checks each time the menu bar panel opens, and shows a new version at the top of the panel. The checks are still optional.
3. Center Top and Center Bottom can now be narrowed to ¼ of the screen. They used to stop at ⅓.
4. Links and screenshots are unchanged.

## 2026-12-22 (later): v0.5.2, fixes

1. **New release: v0.5.2.** https://github.com/lecter255/Lens/releases/tag/v0.5.2
2. Bug fixes and code cleanup, with many more automated tests. No new features, and the shortcuts are the same as in 0.5.1.
3. Links and screenshots are unchanged.

## 2026-12-22: v0.5.1, Center Top and Bottom on two keys

1. **New release: v0.5.1.** https://github.com/lecter255/Lens/releases/tag/v0.5.1
2. Center Top and Center Bottom moved to ⌃⌘↑ and ⌃⌘↓ (Ctrl+Win on a PC keyboard). Holding ⌃⌘, ← and → narrow and widen the window. If the site lists 0.5.0's ⌃⌥⌘↑ / ⌃⌥⌘↓, those are out of date.
3. Links and screenshots are unchanged.

## 2026-12-21: v0.5.0, Center Top and Center Bottom

1. **New release: v0.5.0.** https://github.com/lecter255/Lens/releases/tag/v0.5.0
2. **Center Top and Center Bottom.** ⌃⌥⌘↑ and ⌃⌥⌘↓ put the window in the top or bottom half of the screen, centered left to right.
3. **Adjustable width.** Holding ⌃⌥⌘, ← and → narrow or widen the window through ⅓, ½, ⅔, ¾ and full width, growing from both sides; ↑ and ↓ switch between top and bottom at the same width. Lens remembers the last width, or starts at a fixed ⅓, ½ or ⅔ chosen in Settings.
4. **Panel and HUD.** The menu bar panel has two new tiles with width chips, and the snap HUD shows the width (for example "Center Top · ⅔").
5. Links and the published screenshots are unchanged. The panel now has one more short row of tiles, so the screenshots in docs/screenshots/app/ no longer show every tile.

## 2026-11-30 (late night): v0.4.1, About window trimmed

1. **New release: v0.4.1.** https://github.com/lecter255/Lens/releases/tag/v0.4.1
2. **The app no longer mentions Spectacle or Eric Czarny anywhere visible.** The About window now reads "© 2026 Derek" with a link to Lens's source code on GitHub. The only remaining credit is the README's Credits line and the MIT notice in LICENSE.md (which also ships quietly inside the app). This supersedes the previous entry's note that the About window carries a credit line.
3. **README aligned.** Its Credits now open with "Lens is made by Derek" (linking https://github.com/lecter255), followed by the one Spectacle credit line. The disclaimer and License sections no longer name Eric Czarny; his notice stays in LICENSE.md. If the site credits the author, Derek prefers just "Derek".
4. **Old install command dropped from the README.** Only `curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash` is documented now (confirmed working on a company network). If the site still shows the `raw.githubusercontent.com/.../scripts/install.sh` form, swap it for this one.
5. Links and screenshots are unchanged.

## 2026-11-30 (night): v0.4.0, update notices and one-click updates

1. **New release: v0.4.0.** https://github.com/lecter255/Lens/releases/tag/v0.4.0
2. **Lens can tell people about new versions.** The first time the menu bar panel opens, Lens asks whether it may check for updates when it starts. If the answer is yes, it checks once at each launch. When a newer version is out, the panel shows a banner and the menu bar icon gets a dot.
3. **One-click update.** The banner's Update button downloads the release, verifies its checksum and signing certificate, swaps it in and restarts Lens. Settings and Accessibility access carry over.
4. **Privacy wording changed.** "Makes no network connections" is no longer quite true. The accurate line is: no analytics or accounts, and the only network request is an optional update check (one small file from GitHub) that the user turns on. If the site repeats the old "no network access" claim, it is out of date.
5. Install command and links are unchanged. No new screenshots yet.

## 2026-11-30 (evening): new install command

1. **The install command changed** to `curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash`. It fetches the installer from the latest release instead of raw.githubusercontent.com, which some company networks (Zscaler) block. If the site shows the old `raw.githubusercontent.com/.../scripts/install.sh` command, it still works on most networks but the new one is preferred. The stable link above is updated.
2. **Spectacle is mentioned much less.** The README, docs, release notes and Settings window no longer talk about Spectacle, except for one short credit line ("Lens is inspired by Spectacle by Eric Czarny") in the README's Credits, the About window and the MIT notice in LICENSE. If the site leans on the Spectacle connection, Derek prefers it be kept to a short credit like that.

## 2026-11-30 (later): v0.3.0

1. **New release: v0.3.0.** https://github.com/lecter255/Lens/releases/tag/v0.3.0. Ships the changes in the entry below (no Spectacle names in the code, own settings folder with a one-time copy of existing shortcuts).
2. **Menu bar panel:** the Pause button is gone, replaced by a gear "Settings" button that opens the General tab. The "off for an hour / off in this app" feature was removed. The screenshot `docs/screenshots/app/menu-bar-panel.png` (and any other image showing the panel's bottom row) still shows the old Pause button, so it is slightly out of date.
3. **Launch at login is on by default** for new installs.
4. Item 3 of the entry below ("not yet in a published build") is now out of date: it shipped in v0.3.0.

## 2026-11-30: Spectacle names removed from the code

1. **No more Spectacle naming inside the project.** The Xcode project, scheme, folders and Swift types are now all named Lens (`Lens.xcodeproj`, `Lens/`, `LensCore/`, `LensTests/`). If the site describes the code layout or mentions `SpectacleCore`, it is now `LensCore`. Item 4 of the 2026-11-29 entry uses the old name.
2. **Lens has its own settings folder**, `~/Library/Application Support/Lens/`. It no longer shares a shortcuts file with Spectacle; it copies the old file once on first launch.
3. **Unchanged:** the credit line "inspired by Spectacle by Eric Czarny", the MIT notice, the install command, links and screenshots. This lands in the next release after v0.2.0, not yet in a published build.

## 2026-11-29 (later): v0.2.0

1. **New release: v0.2.0.** https://github.com/lecter255/Lens/releases/tag/v0.2.0. Lens is now more than window snapping: it adds workspaces, a keyboard-driven panel, a grid overlay and moving focus between windows.
2. **Accessibility now survives updates.** Releases are signed with a stable self-signed certificate, so from 0.2 on, updating no longer asks for Accessibility access again (one last re-grant when moving from 0.1.x). Item 2 of the previous entry is out of date.
3. **Workspaces.** Save where every window is and put them all back with one shortcut (three slots, ⌃⌥⇧⌘1/2/3 to save, ⌃⌥⌘1/2/3 to restore), with a Workspaces tab in Settings.
4. **More sizes and custom sizes.** Left 60%, Right 40%, Center 70% and a reading column, plus three custom sizes set in Settings.
5. **Gaps between windows**, from none to 24 points.
6. **Keyboard control of the menu bar panel** (⌃⌥⌘Space): arrow keys, type to filter, Return to apply.
7. **Grid overlay** (⌃⌥⌘G): press two letters to span a window across a 4 × 3 grid; Tab shows a sheet of every shortcut.
8. **Directional focus** (⌃⇧ arrows): jump to the nearest visible window in that direction.
9. No new screenshots yet for these features; the existing ones are still accurate for what they show.

## 2026-11-29

1. **Repo renamed.** `lecter255/spectacle` is now `lecter255/Lens` (https://github.com/lecter255/Lens). Old links redirect, but any link on the site should point at the new name.
2. **New install command.** `curl -fsSL https://raw.githubusercontent.com/lecter255/Lens/master/scripts/install.sh | bash`. Lens is unsigned, so after each install or update macOS asks for Accessibility access again.
3. **No longer a GitHub fork.** The repo was detached from the Spectacle fork network. Describe Lens as "inspired by Spectacle" (by Eric Czarny), not as a fork. Credit and the MIT license notice are kept in the README and LICENSE.md.
4. **All Swift.** The port from Objective-C to Swift is finished. The window layout math is a separate Swift package (`SpectacleCore`) with no macOS dependencies.
5. **Open source.** The repo is public, with a README, contributing guide, code of conduct, security policy, issue templates and a privacy statement (Lens collects nothing and makes no network connections).
6. **Real screenshots.** Mockups were replaced with real screenshots of the app in https://github.com/lecter255/Lens/tree/master/docs/screenshots/app (menu bar panel, snap HUD, corners, halves, Settings, and each welcome tour step). Raw image URLs follow the pattern `https://raw.githubusercontent.com/lecter255/Lens/master/docs/screenshots/app/<file>.png`.
7. **Latest release: v0.1.7.** https://github.com/lecter255/Lens/releases/tag/v0.1.7
8. **Menu bar panel shows shortcuts.** Each layout in the panel shows its keyboard shortcut, and the old More menu was folded into the panel.
9. **Display hotkeys.** Moving a window to the next or previous display now has default shortcuts.
10. **Undo in the tour.** Undo is its own step in the welcome tour.
11. **Mac or PC keyboard.** The welcome tour asks whether you use a Mac or PC keyboard and shows shortcuts to match.
