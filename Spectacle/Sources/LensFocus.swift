import AppKit
import ApplicationServices

/// Moves keyboard focus to the nearest window to the left, right, above or below the front one.
/// It reads the on-screen windows from the window server (front to back, top-left coordinates,
/// the same as accessibility), picks one with `DirectionalFocus`, then raises it through
/// accessibility and activates its app.
enum LensFocus {
  struct OnScreenWindow {
    let pid: pid_t
    let frame: CGRect
  }

  /// A window must show at least this much of itself to be picked.
  static let minimumVisibleFraction = 0.15

  static func focus(_ direction: FocusDirection) {
    guard let current = SpectacleAccessibilityElement.frontmostWindowElement(),
      let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
    else {
      NSSound.beep()
      return
    }
    let currentFrame = current.rectOfElement()
    guard !currentFrame.isNull else {
      NSSound.beep()
      return
    }
    // Skip the front window itself and any window mostly hidden behind others: someone pressing
    // the key means a window they can see.
    let all = onScreenWindows()
    let visible = DirectionalFocus.visibleFractions(frontToBack: all.map { Rect($0.frame) })
    let windows = all.indices.filter { index in
      visible[index] >= minimumVisibleFraction
        && !(all[index].pid == frontPID && isSameFrame(all[index].frame, currentFrame))
    }.map { all[$0] }
    guard
      let index = DirectionalFocus.target(
        from: Rect(currentFrame), candidates: windows.map { Rect($0.frame) }, direction: direction),
      let app = NSRunningApplication(processIdentifier: windows[index].pid)
    else {
      NSSound.beep()
      return
    }
    let target = windows[index]
    let elements = LensWorkspaces.standardWindows(of: app)
    let element = elements.first { isSameFrame($0.rectOfElement(), target.frame) } ?? elements.first
    element?.raise()
    // Activating another app from a background one is unreliable on recent macOS, so ask through
    // accessibility as well, which Lens is already trusted for.
    AXUIElementSetAttributeValue(
      AXUIElementCreateApplication(app.processIdentifier), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    app.activate(options: [.activateIgnoringOtherApps])
    showFeedback(appName: app.localizedName ?? "Window", frame: target.frame)
  }

  /// Ordinary app windows on screen, front to back, leaving out Lens's own, tiny ones and
  /// invisible ones.
  static func onScreenWindows() -> [OnScreenWindow] {
    guard
      let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]]
    else {
      return []
    }
    let ownPID = ProcessInfo.processInfo.processIdentifier
    return list.compactMap { info in
      guard (info[kCGWindowLayer as String] as? Int) == 0,
        let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
        (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
        let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
        let frame = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
        frame.width >= 60, frame.height >= 60
      else {
        return nil
      }
      return OnScreenWindow(pid: pid, frame: frame)
    }
  }

  static func isSameFrame(_ a: CGRect, _ b: CGRect) -> Bool {
    abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2
      && abs(a.height - b.height) <= 2
  }

  /// Names the focused app in the snap HUD, with the window's place on its screen.
  private static func showFeedback(appName: String, frame: CGRect) {
    let appKitFrame = LensWorkspaces.appKitRect(fromAccessibility: frame)
    let center = CGPoint(x: appKitFrame.midX, y: appKitFrame.midY)
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main else {
      return
    }
    let region = WorkspaceLayout.region(of: Rect(appKitFrame), in: Rect(screen.visibleFrame))
    SpectacleSnapHUD.shared.showMessage("Focused \(appName)", detail: nil, region: region)
  }
}
