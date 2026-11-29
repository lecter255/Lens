import AppKit
import ApplicationServices

/// Saves the open windows as a workspace and puts them back. Workspaces are stored in
/// `~/Library/Application Support/Spectacle/Workspaces.json`, next to the shortcuts.
final class LensWorkspaces {
  static let shared = LensWorkspaces()
  static let changedNotification = Notification.Name("LensWorkspacesChangedNotification")

  private(set) var slots: [Workspace?]
  private let fileURL: URL?

  init(fileURL: URL? = LensWorkspaces.defaultFileURL()) {
    self.fileURL = fileURL
    slots = Array(repeating: nil, count: WorkspaceLayout.slotCount)
    load()
  }

  static func defaultFileURL() -> URL? {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Spectacle", isDirectory: true)
      .appendingPathComponent("Workspaces.json")
  }

  /// The name shown for a slot: its saved name, or "Workspace 1" and so on.
  func name(slot: Int) -> String {
    (slots[safe: slot] ?? nil)?.name ?? WorkspaceLayout.defaultName(slot: slot)
  }

  // MARK: - Saving and restoring

  /// Saves the windows on screen into `slot`, keeping the slot's name. Returns the workspace.
  @discardableResult
  func save(slot: Int) -> Workspace? {
    guard slots.indices.contains(slot) else {
      return nil
    }
    let workspace = Workspace(name: name(slot: slot), windows: Self.captureWindows())
    slots[slot] = workspace
    store()
    return workspace
  }

  /// Moves open windows back to where `slot` has them. Returns how many windows moved, or nil if
  /// the slot is empty.
  @discardableResult
  func restore(slot: Int) -> Int? {
    guard let workspace = slots[safe: slot] ?? nil, !workspace.windows.isEmpty else {
      return nil
    }
    let displays = Self.currentDisplays()
    guard let fallback = Self.mainDisplay() ?? displays.first else {
      return 0
    }
    var moved = 0
    var savedByApp: [String: [SavedWindow]] = [:]
    var appOrder: [String] = []
    for window in workspace.windows {
      if savedByApp[window.bundleID] == nil {
        appOrder.append(window.bundleID)
      }
      savedByApp[window.bundleID, default: []].append(window)
    }
    for bundleID in appOrder {
      guard let saved = savedByApp[bundleID],
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first(where: { !$0.isTerminated })
      else {
        continue
      }
      let openWindows = Self.standardWindows(of: app)
      let titles = openWindows.map { $0.stringValue(ofAttribute: kAXTitleAttribute) ?? "" }
      for pair in WorkspaceLayout.assign(saved: saved, openTitles: titles) {
        let frame = WorkspaceLayout.frame(for: saved[pair.saved], displays: displays, fallback: fallback)
        openWindows[pair.open].setRectOfElement(Self.accessibilityRect(fromAppKit: CGRect(frame)))
        moved += 1
      }
    }
    return moved
  }

  func rename(slot: Int, to name: String) {
    guard slots.indices.contains(slot) else {
      return
    }
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if var workspace = slots[slot] {
      workspace.name = trimmed.isEmpty ? WorkspaceLayout.defaultName(slot: slot) : trimmed
      slots[slot] = workspace
    } else {
      slots[slot] = Workspace(name: trimmed.isEmpty ? WorkspaceLayout.defaultName(slot: slot) : trimmed, windows: [])
    }
    store()
  }

  func clear(slot: Int) {
    guard slots.indices.contains(slot) else {
      return
    }
    slots[slot] = nil
    store()
  }

  // MARK: - Reading windows

  /// Every standard, unminimized window of every visible regular app, front app first.
  static func captureWindows() -> [SavedWindow] {
    let displays = currentDisplays()
    var apps = NSWorkspace.shared.runningApplications.filter {
      $0.activationPolicy == .regular && !$0.isHidden && !$0.isTerminated && $0.bundleIdentifier != Bundle.main.bundleIdentifier
    }
    if let front = NSWorkspace.shared.frontmostApplication, let index = apps.firstIndex(of: front) {
      apps.insert(apps.remove(at: index), at: 0)
    }
    var windows: [SavedWindow] = []
    for app in apps {
      guard let bundleID = app.bundleIdentifier else {
        continue
      }
      for element in standardWindows(of: app) {
        let axRect = element.rectOfElement()
        guard !axRect.isNull, axRect.width > 0, axRect.height > 0 else {
          continue
        }
        let frame = appKitRect(fromAccessibility: axRect)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let display = displays.first { CGRect($0.visibleFrame).insetBy(dx: -40, dy: -40).contains(center) }
          ?? mainDisplay() ?? displays.first
        guard let display = display else {
          continue
        }
        windows.append(SavedWindow(
          bundleID: bundleID,
          appName: app.localizedName ?? bundleID,
          title: element.stringValue(ofAttribute: kAXTitleAttribute) ?? "",
          displayID: display.id,
          region: WorkspaceLayout.region(of: Rect(frame), in: display.visibleFrame)))
      }
    }
    return windows
  }

  /// The app's standard windows that aren't minimized, front to back.
  static func standardWindows(of app: NSRunningApplication) -> [SpectacleAccessibilityElement] {
    let appElement = AXUIElementCreateApplication(app.processIdentifier)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
      let elements = value as? [AXUIElement]
    else {
      return []
    }
    return elements.compactMap { element in
      let window = SpectacleAccessibilityElement(underlyingElement: element)
      guard window.stringValue(ofAttribute: kAXSubroleAttribute) == kAXStandardWindowSubrole as String else {
        return nil
      }
      var minimized: CFTypeRef?
      if AXUIElementCopyAttributeValue(element, kAXMinimizedAttribute as CFString, &minimized) == .success,
        (minimized as? Bool) == true
      {
        return nil
      }
      return window
    }
  }

  // MARK: - Displays and coordinates

  static func displayID(of screen: NSScreen) -> String {
    guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
      let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue()
    else {
      return ""
    }
    return CFUUIDCreateString(nil, uuid) as String
  }

  static func currentDisplays() -> [WorkspaceDisplay] {
    NSScreen.screens.map { WorkspaceDisplay(id: displayID(of: $0), visibleFrame: Rect($0.visibleFrame)) }
  }

  static func mainDisplay() -> WorkspaceDisplay? {
    NSScreen.screens.first.map { WorkspaceDisplay(id: displayID(of: $0), visibleFrame: Rect($0.visibleFrame)) }
  }

  /// Accessibility frames have a top-left origin on the primary screen; AppKit's are bottom-left.
  static func appKitRect(fromAccessibility rect: CGRect) -> CGRect {
    let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
    return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
  }

  /// The same conversion the other way (it is its own inverse).
  static func accessibilityRect(fromAppKit rect: CGRect) -> CGRect {
    appKitRect(fromAccessibility: rect)
  }

  // MARK: - Storage

  private func load() {
    guard let fileURL = fileURL, let data = try? Data(contentsOf: fileURL),
      let stored = try? JSONDecoder().decode([Workspace?].self, from: data)
    else {
      return
    }
    for (index, workspace) in stored.enumerated() where slots.indices.contains(index) {
      slots[index] = workspace
    }
  }

  private func store() {
    if let fileURL = fileURL {
      do {
        try FileManager.default.createDirectory(
          at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(slots).write(to: fileURL, options: .atomic)
      } catch {
        NSLog("Lens: unable to save workspaces: %@", error.localizedDescription)
      }
    }
    NotificationCenter.default.post(name: Self.changedNotification, object: self)
  }
}

extension Array {
  subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
