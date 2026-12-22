# Changelog

All notable changes to Lens are documented here.

## Unreleased

### Center Top and Center Bottom

- Both can now be narrowed to 1/4 of the screen's width, like halves and corners. They used to stop
  at 1/3.

### Update checks

- With update checks on, Lens also checks each time the menu bar panel opens, not only when it starts,
  and shows a newer version at the top of the panel. With checks off, it still sends nothing. The
  switch in Settings > General is now called **Check for updates automatically**.

### Fixes

- Settings > Layouts shows a shortcut's current keys the first time it opens, instead of "Click to
  record".
- Changing a shortcut in Settings, or restoring the defaults, no longer stops the arrow keys from
  resizing Center Top and Center Bottom until Lens is restarted.
- Undoing a move to another display puts the window back on the display it came from.
- A window whose app is too busy to answer is no longer pushed aside or off the edge of the screen.
- Redo after a new move no longer jumps to a position from before that move.
- If `Shortcuts.json` or `Workspaces.json` can't be read, for example after a typo while editing it by
  hand, Lens keeps a copy (`Shortcuts.unreadable.json`) before it saves a new one.
- Clicking a shortcut box twice, or closing Settings while recording, no longer leaves system
  shortcuts such as Mission Control's turned off while Lens is in front.

### About window

- The app no longer names or links Spectacle or its author anywhere people can see it. The About
  window shows "© 2026 Derek" and the link to Lens's source code. The README credits Derek
  first and keeps one Spectacle credit line. The credit stays in
  the README and LICENSE.md, and LICENSE.md (with the original MIT copyright notice) now ships
  inside the app's Resources folder. CI fails if a bundled .strings or .rtf file names Spectacle.

### Updates

- Lens can tell you when a newer version is out. The first time you open the menu bar panel it asks
  whether it may check for updates when it starts; nothing is sent until you say yes. With checks
  on, Lens fetches one small `latest.json` file from GitHub Releases at startup.
- When a newer version is out, the panel shows a banner and the menu bar icon gets a dot. **Update**
  downloads the release, checks its SHA-256 and that it is signed with the same certificate,
  replaces Lens and restarts it. Settings and Accessibility access carry over.
- Settings > General has a **Check for updates when Lens starts** switch and a **Check for Updates**
  button. The Release workflow attaches `latest.json` to every release.

### Project

- The Xcode project, scheme, folders and Swift types are all named Lens now: `Lens.xcodeproj`,
  `Lens`, `LensCore` and `LensTests`. The bundle identifier is unchanged, so the Accessibility
  permission carries over.
- Lens keeps its shortcuts and workspaces in its own folder, `~/Library/Application Support/Lens/`.
  The first launch copies them from the old folder and renames old settings keys once; Lens never
  touches the old folder again.
- Ready for open source: a new README, a privacy policy (Lens collects nothing and makes no network
  connections), a code of conduct, a security policy and updated contributing guide and issue forms.
  The About window's credits now credit Spectacle by Eric Czarny instead of the old icon artwork,
  which Lens no longer uses.
- The repository is now `lecter255/Lens`; the old `lecter255/spectacle` address redirects for now.
- The install command is now
  `curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash`. Each
  release attaches `install.sh`, so installing no longer needs raw.githubusercontent.com, which some
  company networks block.

### Name and icon

- The app is now called **Lens**, with a new app icon (a lens with its left half tinted) and a
  matching menu bar icon. The app file is `Lens.app`. The bundle identifier is unchanged, so
  existing shortcuts, settings and the Accessibility permission carry over.

### Interface

- The Pause button and the old "Disable for an hour" and "Disable in this app" options are gone.
  A Settings button (gear) takes their place in the menu bar panel.
- New installs start with "Launch Lens at login" turned on. Existing installs keep their choice.
- The menu bar panel now holds everything the old status menu did, so the "More" menu is gone.
  The grid has 16 layouts (← Third and Third →, Smaller and Larger, and ← Display and Display →
  joined the halves, corners, Center and Fill), with Undo and Redo below. A row of small buttons
  above Quit opens Shortcuts, toggles the Snap HUD, picks Appearance (Auto, Light, Dark), opens
  Settings on the General tab, and shows About. Right-clicking the menu bar icon now
  opens the panel too.
- The menu bar panel shows each layout's keyboard shortcut under its tile, and under the Display
  and Undo buttons. The labels follow your shortcuts (rebind one and the panel shows the new keys)
  and your Mac or PC keyboard setting.
- A first-run tour: it asks for Accessibility access (and moves on by itself once it's granted),
  then has you try a half, a corner and Fill Screen on the tour's own window, with the real
  shortcut shown as keycaps. Replay it from Settings > General > Show Welcome Tour.
- Choose which sizes a held-key resize steps through: the settings inspector for any half or
  corner has "Press again for" toggles for ¼, ⅓, ⅔ and ¾ (½ is always on). The snap HUD shows only
  the chosen sizes.
- A new settings window replaces the old preferences window. The Layouts tab shows every shortcut
  as a card, grouped into halves, corners, center/fill/size, thirds, displays and history; selecting
  one opens an inspector with its shortcut recorder and, for halves and corners, the sizes it steps
  through. The General tab holds launch at login, the menu bar icon, Appearance (Match System,
  Light, Dark), the snap HUD toggle and Restore Default Shortcuts.
- Clicking the menu bar icon opens a layout panel instead of a long menu: a grid of 12 layouts
  for the front window with its current layout highlighted, its size with one-click size chips
  (¼ ⅓ ½ ⅔ ¾) for halves and corners, Display and Undo buttons, Edit Shortcuts and Quit. The panel
  never steals focus from the window being moved. Right-click (or Control-click) the icon, or
  choose More in the panel, for the full menu.
- A snap HUD appears near the bottom of the screen after each window action, naming the layout and,
  for halves and corners, the current size, the sizes it steps through, and what pressing again
  does. It never takes focus or clicks. Turn it off with "Show Snap HUD" in the status menu.
- Light and dark appearance: the app follows the system setting by default, and the status menu's
  Appearance submenu can force Light or Dark.

### Window management

- Halves and corners grow and shrink while the shortcut's modifier keys stay held: after snapping
  to the left half, → grows the window and ← shrinks it, through 1/4, 1/3, 1/2, 2/3 and 3/4, stopping
  at either end. Releasing the modifiers ends the adjustment and the next press starts at 1/2. This
  replaces upstream's wrap-around 1/2 → 2/3 → 1/3 cycle on repeated presses. The logic is
  `ResizeSession` in SpectacleCore.
- On screens with an odd pixel width, right-side half and corner positions are now flush with the
  right edge instead of leaving a 1px gap.

### Build and tooling

- Builds on current Xcode and macOS SDKs. The minimum deployment target was raised to macOS 10.13, the
  oldest version current Xcode can target (previously 10.9).
- Removed Carthage and every third-party dependency.
- Ported the test suite from Specta/Expecta/OCMockito (all unmaintained) to plain XCTest with
  hand-written test doubles. All 99 original test cases are preserved, plus one new test.
- The app skips its launch side effects (global hot keys, status item, accessibility prompt) when
  hosting unit tests, so tests can run unattended in CI instead of hanging on a modal dialog.
- Replaced Travis CI (`xcode8.2`, long defunct) with GitHub Actions.
- `CFBundleVersion` is derived from `git rev-list --count HEAD` and no longer assumes a `master`
  branch exists.
- Replaced APIs deprecated as of macOS 10.13 so the project still builds with warnings treated
  as errors.

- CI uploads an unsigned Release build of the app on every run, for testing on a real Mac.
- Removed an unused asset set that worked around a macOS 10.9 crash.
- Added GitHub issue templates for bug reports and feature requests.

- Started a gradual port to Swift. The window layout logic now lives in `SpectacleCore`, a Swift
  package ported from the bundled JavaScript and tested against every case in the existing specs.
  It has no macOS dependencies, so it is also built and tested on Linux in CI. The app uses it in
  place of the JavaScript calculations, which (with JavaScriptCore) have been removed.
- Screen selection (which display a window is on, and where Next/Previous Display sends it) moved
  into `SpectacleCore` too, with its first unit tests.
- The minimum macOS version is now 11 (Big Sur), up from 10.13, so the app can use the Swift
  runtime built into macOS and, later, SwiftUI.

### Identity and security

- New bundle identifier (`io.github.lecter255.Spectacle`) so Lens doesn't collide with the
  original app's preferences, Accessibility permission, or login item.
- Removed the Sparkle auto-updater. It pointed at the original project's update feed
  (`spectacleapp.com`), which Lens does not control, and used DSA signatures, which Sparkle
  has since deprecated. Updates can come back later with a feed and EdDSA keys owned by this project.

### Fixes

- Shortcuts added after you first saved yours (such as Move to Next/Previous Display,
  ⌃⌥⌘→ and ⌃⌥⌘←) now get their default keys, unless another shortcut already uses those keys.
- **Launch at login** works again on macOS 13 and later, using `SMAppService`. The
  `LSSharedFileList` API it relied on no longer works on current macOS; it is kept only as a
  fallback for older systems.
- **Open System Settings** in the Accessibility prompt now opens Privacy & Security >
  Accessibility directly on every supported macOS version. The old bundled AppleScript drove a
  System Preferences pane that no longer exists and needed an extra Automation permission.
- The Accessibility access dialog no longer blocks the app. It used to be app-modal, so the menu
  bar item and preferences were unusable until you clicked a button, and it never noticed when
  access was granted. It is now an ordinary window that closes itself once access is granted.
- Fixed a crash when choosing "Disable for *application*" while an app without a bundle
  identifier was frontmost.
- Fixed an inverted check in `SpectacleShortcutManager -updateShortcut:`. While shortcuts were
  enabled, every update returned early. Even without that, the old key combination would have been
  re-registered under the new shortcut.
- Fixed undefined behaviour (`id = ++id`) when assigning hot key IDs.
- Fixed a NULL dereference and a CoreFoundation leak in `SpectacleAccessibilityElement` when a
  window's position or size couldn't be read, and hardened the other accessibility helpers against
  NULL and unexpected value types.
- Turning the status bar icon on and off repeatedly no longer adds duplicate menu bar items.
- Moved the status item to the `NSStatusBarButton` API.
- The order of displays for "Next Display" and "Previous Display" is now well defined. The sort
  comparator returned raw coordinate differences instead of an ordering, which the sort doesn't
  support.
- Spectacle always ignores its own shortcuts while it is the frontmost app, whatever its bundle
  identifier, so the shortcut recorder keeps working.
