/// A saved arrangement of windows that one shortcut brings back.
///
/// Each window is remembered by its app, its title and where it sat as a share of its display, so
/// a workspace still fits if a display's resolution changes. The app does the Accessibility work;
/// the matching and geometry here are plain values so they can be tested anywhere.
public struct Workspace: Codable, Equatable {
  public var name: String
  public var windows: [SavedWindow]

  public init(name: String, windows: [SavedWindow]) {
    self.name = name
    self.windows = windows
  }

  /// "5 windows · 2 displays", or "Empty".
  public var summary: String {
    if windows.isEmpty {
      return "Empty"
    }
    let windowCount = windows.count == 1 ? "1 window" : "\(windows.count) windows"
    let displays = Set(windows.map(\.displayID)).count
    return displays > 1 ? "\(windowCount) · \(displays) displays" : windowCount
  }

  /// The apps in the workspace, in the order they were saved, without repeats.
  public var appNames: [String] {
    var seen = Set<String>()
    return windows.compactMap { window in
      seen.insert(window.appName).inserted ? window.appName : nil
    }
  }
}

public struct SavedWindow: Codable, Equatable {
  /// The app's bundle identifier.
  public var bundleID: String
  /// The app's name, for showing in Settings.
  public var appName: String
  /// The window's title when it was saved. May be empty.
  public var title: String
  /// The display the window was on (its UUID string), or "" if unknown.
  public var displayID: String
  /// Where the window was, as a share of the display's visible frame with a top-left origin.
  public var region: Rect

  public init(bundleID: String, appName: String, title: String, displayID: String, region: Rect) {
    self.bundleID = bundleID
    self.appName = appName
    self.title = title
    self.displayID = displayID
    self.region = region
  }
}

/// A display Lens can put windows on: its UUID string and visible frame (bottom-left origin).
public struct WorkspaceDisplay: Equatable {
  public var id: String
  public var visibleFrame: Rect

  public init(id: String, visibleFrame: Rect) {
    self.id = id
    self.visibleFrame = visibleFrame
  }
}

public enum WorkspaceLayout {
  /// How many workspaces there are, each with its own pair of shortcuts.
  public static let slotCount = 3

  /// The default name for a slot, counting from 1.
  public static func defaultName(slot: Int) -> String {
    "Workspace \(slot + 1)"
  }

  /// `window` as a share of `screen`, with a top-left origin, clamped to the screen.
  public static func region(of window: Rect, in screen: Rect) -> Rect {
    SnapFeedback.region(of: window, in: screen)
  }

  /// Where a saved window goes: on its own display if it is connected, otherwise on `fallback`
  /// (usually the main display), at the same share of the screen.
  public static func frame(for window: SavedWindow, displays: [WorkspaceDisplay], fallback: WorkspaceDisplay) -> Rect {
    let display = displays.first { $0.id == window.displayID && !window.displayID.isEmpty } ?? fallback
    return CustomLayouts.frame(for: window.region, in: display.visibleFrame)
  }

  /// Pairs one app's saved windows with its open windows. Exact title matches come first; the rest
  /// pair up in order (front to back). Returns (saved index, open index) pairs.
  public static func assign(saved: [SavedWindow], openTitles: [String]) -> [(saved: Int, open: Int)] {
    var pairs: [(saved: Int, open: Int)] = []
    var usedOpen = Set<Int>()
    var unmatchedSaved: [Int] = []
    for (savedIndex, window) in saved.enumerated() {
      if !window.title.isEmpty,
        let openIndex = openTitles.indices.first(where: { !usedOpen.contains($0) && openTitles[$0] == window.title })
      {
        pairs.append((savedIndex, openIndex))
        usedOpen.insert(openIndex)
      } else {
        unmatchedSaved.append(savedIndex)
      }
    }
    var remainingOpen = openTitles.indices.filter { !usedOpen.contains($0) }.makeIterator()
    for savedIndex in unmatchedSaved {
      guard let openIndex = remainingOpen.next() else {
        break
      }
      pairs.append((savedIndex, openIndex))
    }
    return pairs.sorted { $0.saved < $1.saved }
  }
}
