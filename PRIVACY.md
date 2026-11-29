# Privacy

_Last updated: 29 November 2026_

Lens is a window manager that runs entirely on your Mac. It does not collect, store or share any
personal data with anyone, including the people who make it.

## What Lens does not do

1. No analytics, telemetry or usage tracking.
2. No crash reporting.
3. No accounts or sign-in.
4. No automatic update checks. The app itself makes no network connections at all.
5. No advertising.

## What Lens accesses on your Mac

1. **Accessibility.** With your permission, Lens uses the macOS Accessibility API to find the
   frontmost window and read and change its position and size. It does this only when you use a
   shortcut or the menu bar panel. It does not read the contents of windows or what you type.
2. **Global keyboard shortcuts.** Lens registers the shortcuts you set up with macOS, so it is told
   only when one of those key combinations is pressed. The one exception: while the menu bar panel
   is open, Lens watches for the Escape key so it can close the panel. Key presses are never
   recorded, saved or sent anywhere.
3. **Settings.** Your shortcuts are saved in `~/Library/Application Support/Spectacle/Shortcuts.json`
   (the folder name is shared with Spectacle so existing shortcuts carry over), and your other
   settings in Lens's preferences. Both stay on your Mac. Delete them to reset Lens.
4. **Launch at login**, only if you turn it on.

## Downloads

The install script and the Releases page download Lens from GitHub. GitHub handles those requests
under [its own privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement).
The Lens maintainers don't receive any information about who downloads or uses Lens.

## Questions

If this policy changes, the change will be visible in this file's history. Questions are welcome in
[GitHub Issues](https://github.com/lecter255/spectacle/issues).
