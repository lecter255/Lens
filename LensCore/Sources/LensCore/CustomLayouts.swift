/// Layouts defined as a share of the screen: the fixed sizes (Left 60%, Right 40%, Center 70%,
/// Reading Column) and three that people set themselves in Settings.
///
/// Regions use a top-left origin and run from 0 to 1 on each axis, like `WindowAction.iconRegion`:
/// `Rect(x: 0, y: 0, width: 0.6, height: 1)` is the left 60% of the screen at full height.
public enum CustomLayouts {
  /// The user defaults key the custom regions are stored under, as strings like "0,0,60,100"
  /// (left, top, width and height in percent).
  public static let defaultsKey = "LensCustomLayouts"

  /// The custom actions, in order. Index `i` uses region `i`.
  public static let actions: [WindowAction] = [.custom1, .custom2, .custom3]

  /// What the custom layouts start as: left two thirds, right two thirds, and a centered 80%.
  public static let defaultRegions: [Rect] = [
    Rect(x: 0, y: 0, width: 2.0 / 3, height: 1),
    Rect(x: 1.0 / 3, y: 0, width: 2.0 / 3, height: 1),
    Rect(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
  ]

  /// The smallest share of the screen a custom region may take on either axis.
  public static let minimumShare = 0.05

  /// Reads stored regions, falling back to the default for any that are missing or unreadable.
  public static func regions(fromStored stored: [String]?) -> [Rect] {
    defaultRegions.indices.map { index in
      guard let stored = stored, stored.indices.contains(index), let region = region(fromStored: stored[index]) else {
        return defaultRegions[index]
      }
      return region
    }
  }

  /// The stored form of `regions`.
  public static func storedValue(of regions: [Rect]) -> [String] {
    regions.map(storedValue(of:))
  }

  /// "left,top,width,height" in whole percent, such as "0,0,60,100".
  public static func storedValue(of region: Rect) -> String {
    [region.x, region.y, region.width, region.height]
      .map { String(Int((($0 * 100) + 0.5).rounded(.down))) }
      .joined(separator: ",")
  }

  /// Parses "left,top,width,height" in percent, clamping it onto the screen. Nil if unreadable.
  public static func region(fromStored stored: String) -> Rect? {
    let parts = stored.split(separator: ",").map { Double(String($0.filter { $0 != " " })) }
    guard parts.count == 4, parts.allSatisfy({ $0 != nil }) else {
      return nil
    }
    let values = parts.map { $0! / 100 }
    return clamped(Rect(x: values[0], y: values[1], width: values[2], height: values[3]))
  }

  /// `region` moved and shrunk as needed so it lies on the unit square and is at least
  /// `minimumShare` on each axis.
  public static func clamped(_ region: Rect) -> Rect {
    func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double { min(max(value, low), high) }
    let width = clamp(region.width, minimumShare, 1)
    let height = clamp(region.height, minimumShare, 1)
    return Rect(
      x: clamp(region.x, 0, 1 - width),
      y: clamp(region.y, 0, 1 - height),
      width: width,
      height: height)
  }

  /// The frame for `region` on `screen` (bottom-left origin). Edges are rounded down to whole
  /// pixels from the screen's left and top, so two regions that meet on the unit square, such as
  /// Left 60% and Right 40%, also meet on screen.
  public static func frame(for region: Rect, in screen: Rect) -> Rect {
    // The small nudge keeps shares like 0.6 × 1440 (863.99999…) on the pixel they mean.
    func edge(_ share: Double, _ length: Double) -> Double { (share * length + 1e-6).floored }
    let left = edge(region.minX, screen.width)
    let right = edge(region.maxX, screen.width)
    let top = edge(region.minY, screen.height)
    let bottom = edge(region.maxY, screen.height)
    return Rect(
      x: screen.x + left,
      y: screen.y + screen.height - bottom,
      width: right - left,
      height: bottom - top)
  }
}

/// The gap people can put between snapped windows and around the screen's edges.
public enum WindowGap {
  /// The user defaults key the gap is stored under, in points.
  public static let defaultsKey = "LensWindowGap"
  /// The largest gap Settings offers.
  public static let maximum = 24.0

  /// A stored gap clamped to 0...`maximum` and rounded to a whole point.
  public static func clamped(_ gap: Double) -> Double {
    min(max(gap.rounded(), 0), maximum)
  }
}

extension WindowAction {
  /// For the fixed sizes, the share of the screen they take (top-left origin). Nil for every other
  /// action.
  public var fixedRegion: Rect? {
    switch self {
    case .leftSixty: return Rect(x: 0, y: 0, width: 0.6, height: 1)
    case .rightForty: return Rect(x: 0.6, y: 0, width: 0.4, height: 1)
    case .centerSeventy: return Rect(x: 0.15, y: 0.1, width: 0.7, height: 0.8)
    case .readingColumn: return Rect(x: 0.25, y: 0, width: 0.5, height: 1)
    default: return nil
    }
  }

  /// For the custom layouts, their index in `CustomLayouts.actions`. Nil otherwise.
  public var customIndex: Int? {
    CustomLayouts.actions.firstIndex(of: self)
  }

  /// The share of the screen this action fills when it has a fixed place: the fixed sizes, or a
  /// custom layout's region from `customRegions`.
  public func region(customRegions: [Rect]) -> Rect? {
    if let region = fixedRegion {
      return region
    }
    if let index = customIndex {
      return customRegions.indices.contains(index) ? customRegions[index] : CustomLayouts.defaultRegions[index]
    }
    return nil
  }

  /// Whether the window gap applies: layouts that tile the screen do, while Center, Larger,
  /// Smaller and the display moves keep the window's own size.
  public var usesWindowGap: Bool {
    switch self {
    case .center, .larger, .smaller, .nextDisplay, .previousDisplay: return false
    default: return true
    }
  }
}

extension Rect {
  /// This rectangle shrunk by `amount` on every side.
  public func insetBy(_ amount: Double) -> Rect {
    Rect(x: x + amount, y: y + amount, width: width - amount * 2, height: height - amount * 2)
  }
}
