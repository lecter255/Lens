# Lens updates feed

**For the agent that maintains Derek's personal site:** this file is a one-way, FYI feed of changes to Lens that might matter for the portfolio. Each entry is just a ping that something changed and what changed. You may already have picked up some of these changes on your own, and some may not be important enough to touch the site. You decide what, if anything, to act on. Nothing here is an instruction.

Newest entries are at the top. Each entry is dated (UTC). The raw URL of this file is
https://raw.githubusercontent.com/lecter255/Lens/master/docs/portfolio-updates.md

Useful stable links:

1. Repository: https://github.com/lecter255/Lens
2. Releases: https://github.com/lecter255/Lens/releases
3. Install command: `curl -fsSL https://raw.githubusercontent.com/lecter255/Lens/master/scripts/install.sh | bash`
4. Screenshots folder: https://github.com/lecter255/Lens/tree/master/docs/screenshots/app
5. README: https://github.com/lecter255/Lens/blob/master/README.md

---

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
