# Privacy

_Last updated: 22 December 2026_

Lens is a window manager that runs entirely on your Mac. It does not collect, store or share any
personal data with anyone, including the people who make it.

## What Lens does not do

1. No analytics, telemetry or usage tracking.
2. No crash reporting.
3. No accounts or sign-in.
4. No network connections unless you ask for update checks (see below).
5. No advertising.

## What Lens accesses on your Mac

1. **Accessibility.** With your permission, Lens uses the macOS Accessibility API to find the
   frontmost window and read and change its position and size. It does this only when you use a
   shortcut or the menu bar panel. It does not read the contents of windows or what you type.
2. **Global keyboard shortcuts.** Lens registers the shortcuts you set up with macOS, so it is told
   only when one of those key combinations is pressed. The one exception: while the menu bar panel
   is open, Lens watches for the Escape key so it can close the panel. Key presses are never
   recorded, saved or sent anywhere.
3. **Settings.** Your shortcuts and saved workspaces are kept in
   `~/Library/Application Support/Lens/`, and your other settings in Lens's preferences. Both stay on your Mac. Delete them to reset Lens.
4. **Launch at login**, only if you turn it on.

## Update checks

From version 0.4, the first time you open the menu bar panel Lens asks whether it may check for
updates automatically. Nothing is sent until you answer yes. You can change your answer at any
time with **Check for updates automatically** in Settings > General.

1. With checks on, each time Lens starts and (from version 0.5.3) each time you open the menu bar
   panel, it fetches one small file, `latest.json`, from
   `https://github.com/lecter255/Lens/releases/latest/download/latest.json`. **Check for Updates** in
   Settings fetches the same file once.
2. The request carries no identifier, no settings and no usage data. Like any web request, it
   reveals your IP address to GitHub, and it identifies itself only as "Lens".
3. If a newer version is available and you click **Update**, Lens downloads `Lens.zip` from the same
   GitHub release, checks its checksum and signature, and replaces itself.
4. With checks off, Lens makes no network connections at all.

## Downloads

The install script, the Releases page and the update check download from GitHub. GitHub handles those requests
under [its own privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement).
The Lens maintainers don't receive any information about who downloads or uses Lens.

## Questions

If this policy changes, the change will be visible in this file's history. Questions are welcome in
[GitHub Issues](https://github.com/lecter255/Lens/issues).
