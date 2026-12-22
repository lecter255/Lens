/// Grows and shrinks a half or corner while the shortcut's modifier keys stay held.
///
/// The first press of a half or corner shortcut snaps the window to 1/2 and starts a session.
/// While the modifiers stay held, pressing the same shortcut again moves the window's free edge
/// towards its anchored edge (shrink), and pressing the mirror shortcut moves it away (grow). For
/// a left half, that means ← shrinks and → grows; for a top half, ↑ shrinks and ↓ grows. Corners
/// work the same way on their width, so upper left grows with upper right, and their height stays
/// at 1/2. Sizes step through 1/4, 1/3, 1/2, 2/3 and 3/4 and stop at either end; people can turn
/// off any of them except 1/2 (see `ResizeSizePreference`).
///
/// Center Top and Center Bottom work on their width instead, around the screen's center. While
/// their modifiers stay held, any press on ← narrows, → widens, ↑ moves to Center Top and ↓ to
/// Center Bottom at the same width (see `ArrowKey`). Without arrow information, the previous and
/// next display shortcuts narrow and widen, and Center Top or Center Bottom switch. Their widths are
/// `CenterBand.widths`, and the session starts at the width chosen in Settings.
public struct ResizeSession: Equatable {
  /// Every size a session can step through, smallest first. The default set.
  public static let sizes: [Fraction] = [
    Fraction(numerator: 1, denominator: 4),
    Fraction(numerator: 1, denominator: 3),
    Fraction(numerator: 1, denominator: 2),
    Fraction(numerator: 2, denominator: 3),
    Fraction(numerator: 3, denominator: 4),
  ]


  /// What a press does to the window during a session.
  public enum Step: Equatable {
    case grow
    case shrink
    /// Center Top to Center Bottom or back, keeping the width.
    case switchTo(WindowAction)
  }

  /// The half or corner the session started with. Its anchored edge stays put. For Center Top and
  /// Center Bottom, the one shown now.
  public private(set) var action: WindowAction
  /// The sizes this session steps through, smallest first. Always includes 1/2.
  public let sizes: [Fraction]
  /// The index in `sizes` of the window's current size.
  public private(set) var sizeIndex: Int

  /// The window's current size.
  public var fraction: Fraction { sizes[sizeIndex] }

  /// Starts a session at 1/2, or returns nil if `action` isn't a half, corner or center band.
  /// `sizes` is cleaned up with `ResizeSizePreference.normalized`, so it is sorted and contains
  /// 1/2. Center bands ignore `sizes`, step through `CenterBand.widths` and start at
  /// `centerWidth`.
  public init?(
    action: WindowAction, sizes: [Fraction] = ResizeSession.sizes, centerWidth: Fraction = .oneHalf
  ) {
    if action.isCenterBand {
      self.action = action
      self.sizes = CenterBand.widths
      self.sizeIndex = CenterBand.widths.firstIndex(of: centerWidth) ?? CenterBand.widths.firstIndex(of: .oneHalf)!
      return
    }
    guard action.resizeMirror != nil else {
      return nil
    }
    let sizes = ResizeSizePreference.normalized(sizes)
    self.action = action
    self.sizes = sizes
    self.sizeIndex = sizes.firstIndex(of: .oneHalf) ?? 0
  }

  /// What pressing `incoming` does during a session that started with `anchor`, or nil if
  /// `incoming` isn't part of that session (another axis, another row, or not a half or corner).
  public static func step(for incoming: WindowAction, anchor: WindowAction) -> Step? {
    if anchor.isCenterBand {
      switch incoming {
      case .nextDisplay: return .grow
      case .previousDisplay: return .shrink
      case .centerTop, .centerBottom: return .switchTo(incoming)
      default: return nil
      }
    }
    if incoming == anchor, anchor.resizeMirror != nil {
      return .shrink
    }
    if incoming == anchor.resizeMirror {
      return .grow
    }
    return nil
  }

  /// What a press on `arrow` does during a Center Top or Center Bottom session, whatever shortcut
  /// the key belongs to. Nil for other sessions.
  public static func step(for arrow: ArrowKey, anchor: WindowAction) -> Step? {
    guard anchor.isCenterBand else {
      return nil
    }
    switch arrow {
    case .left: return .shrink
    case .right: return .grow
    case .up: return .switchTo(.centerTop)
    case .down: return .switchTo(.centerBottom)
    }
  }

  /// Applies a press of `incoming`, whose key is `arrow` if it is an arrow key. Returns false,
  /// leaving the session unchanged, if the press isn't part of this session. At either end of
  /// `sizes` the size stays where it is.
  public mutating func apply(_ incoming: WindowAction, arrow: ArrowKey? = nil) -> Bool {
    let arrowStep = arrow.flatMap { Self.step(for: $0, anchor: action) }
    guard let step = arrowStep ?? Self.step(for: incoming, anchor: action) else {
      return false
    }
    switch step {
    case .grow:
      sizeIndex = min(sizeIndex + 1, sizes.count - 1)
    case .shrink:
      sizeIndex = max(sizeIndex - 1, 0)
    case .switchTo(let other):
      action = other
    }
    return true
  }
}

/// Decides, press by press, what layout to apply, given which modifier keys are held.
///
/// The modifier flags are opaque bit masks (the app passes `CGEventFlags` raw values) so this stays
/// free of platform types. A session lasts while every modifier that was held when it started is
/// still held; letting go of any of them ends it, and the next press starts fresh at 1/2.
public struct ResizeSessionTracker: Equatable {
  /// What to lay out for one press.
  public struct Layout: Equatable {
    public var action: WindowAction
    public var fraction: Fraction
  }

  public private(set) var session: ResizeSession?
  /// The sizes new sessions step through. A running session keeps the sizes it started with.
  public var sizes: [Fraction] = ResizeSession.sizes
  /// The width Center Top and Center Bottom start at, from `CenterBandStartWidth`.
  public var centerWidth: Fraction = .oneHalf
  /// The modifiers held when the session started.
  public private(set) var sessionModifiers: UInt64 = 0

  public init() {}

  /// The layout for a press of `action` while `heldModifiers` are down, updating the session.
  /// `arrow` is the pressed key when it is an arrow key, so that a Center Top or Center Bottom
  /// session can follow ← → ↑ ↓ whichever shortcut they belong to.
  public mutating func layout(for action: WindowAction, heldModifiers: UInt64, arrow: ArrowKey? = nil) -> Layout {
    modifiersChanged(heldModifiers)
    if var continuing = session, continuing.apply(action, arrow: arrow) {
      session = continuing
      return Layout(action: continuing.action, fraction: continuing.fraction)
    }
    session = nil
    // A press with no modifiers held (from the menu, say) can't be followed by a held-key
    // adjustment, so it doesn't start a session.
    if heldModifiers != 0, let started = ResizeSession(action: action, sizes: sizes, centerWidth: centerWidth) {
      session = started
      sessionModifiers = heldModifiers
      return Layout(action: action, fraction: started.fraction)
    }
    return Layout(action: action, fraction: action.isCenterBand ? CenterBand.clamped(centerWidth) : .oneHalf)
  }

  /// Ends the session if any of its modifiers is no longer held.
  public mutating func modifiersChanged(_ heldModifiers: UInt64) {
    if session != nil, heldModifiers & sessionModifiers != sessionModifiers {
      endSession()
    }
  }

  public mutating func endSession() {
    session = nil
    sessionModifiers = 0
  }
}

extension WindowAction {
  /// Whether this is Center Top or Center Bottom.
  public var isCenterBand: Bool {
    self == .centerTop || self == .centerBottom
  }

  /// The sizes a session started with this action steps through, with every size turned on.
  /// Empty for actions that don't take part in resize sessions.
  public var sessionSizes: [Fraction] {
    if isCenterBand {
      return CenterBand.widths
    }
    return resizeMirror == nil ? [] : ResizeSession.sizes
  }

  /// The half or corner on the other side of the same axis, whose shortcut grows a session started
  /// with this one. Nil for actions that don't take part in resize sessions.
  public var resizeMirror: WindowAction? {
    switch self {
    case .leftHalf: return .rightHalf
    case .rightHalf: return .leftHalf
    case .topHalf: return .bottomHalf
    case .bottomHalf: return .topHalf
    case .upperLeft: return .upperRight
    case .upperRight: return .upperLeft
    case .lowerLeft: return .lowerRight
    case .lowerRight: return .lowerLeft
    default: return nil
    }
  }
}

/// Which of `ResizeSession.sizes` people want a session to step through, stored in user defaults
/// as strings like "1/4".
public enum ResizeSizePreference {
  public static let defaultsKey = "LensResizeSizes"

  /// Sorts `sizes`, drops duplicates and anything not in `ResizeSession.sizes`, and adds 1/2,
  /// where every session starts.
  public static func normalized(_ sizes: [Fraction]) -> [Fraction] {
    ResizeSession.sizes.filter { $0 == .oneHalf || sizes.contains($0) }
  }

  /// The sizes from a stored value, or every size when nothing is stored.
  public static func sizes(fromStored stored: [String]?) -> [Fraction] {
    guard let stored = stored else {
      return ResizeSession.sizes
    }
    return normalized(ResizeSession.sizes.filter { stored.contains($0.storedValue) })
  }

  /// The value to store for `sizes`.
  public static func storedValue(for sizes: [Fraction]) -> [String] {
    normalized(sizes).map(\.storedValue)
  }
}

extension Fraction {
  /// "1/4" and so on: how a size is written in user defaults.
  public var storedValue: String {
    "\(Int(numerator))/\(Int(denominator))"
  }
}

/// Center Top and Center Bottom: the top or bottom half of the screen, centered left to right, at
/// a width that a held-key session or the panel can change.
public enum CenterBand {
  public static let full = Fraction(numerator: 1, denominator: 1)

  /// Every width, narrowest first.
  public static let widths: [Fraction] = [
    Fraction(numerator: 1, denominator: 4),
    Fraction(numerator: 1, denominator: 3),
    .oneHalf,
    Fraction(numerator: 2, denominator: 3),
    Fraction(numerator: 3, denominator: 4),
    full,
  ]

  /// `width` if it is one of `widths`, otherwise 1/2.
  public static func clamped(_ width: Fraction) -> Fraction {
    widths.contains(width) ? width : .oneHalf
  }

  /// The width stored as `stored` ("2/3" and so on), or nil if it isn't one of `widths`.
  public static func width(fromStored stored: String?) -> Fraction? {
    widths.first { $0.storedValue == stored }
  }
}

/// The width Center Top and Center Bottom start at, as chosen in Settings.
public enum CenterBandStartWidth: String, CaseIterable {
  case oneThird = "1/3"
  case oneHalf = "1/2"
  case twoThirds = "2/3"
  /// Whatever width the window had the last time, starting at 1/2.
  case lastUsed = "last"

  /// The user defaults key the choice is stored under.
  public static let defaultsKey = "LensCenterBandStartWidth"
  /// The user defaults key the last width used is stored under, as "2/3" and so on.
  public static let lastUsedDefaultsKey = "LensCenterBandLastWidth"

  /// Reads a stored value, falling back to `.lastUsed` for nil or anything unrecognized.
  public init(storedValue: String?) {
    self = storedValue.flatMap(CenterBandStartWidth.init(rawValue:)) ?? .lastUsed
  }

  /// The width to start at, given the stored last width.
  public func width(lastUsed: String?) -> Fraction {
    switch self {
    case .lastUsed: return CenterBand.width(fromStored: lastUsed) ?? .oneHalf
    default: return CenterBand.width(fromStored: rawValue) ?? .oneHalf
    }
  }

  public var title: String {
    switch self {
    case .oneThird: return "⅓ of the screen"
    case .oneHalf: return "½ of the screen"
    case .twoThirds: return "⅔ of the screen"
    case .lastUsed: return "Last width used"
    }
  }
}

/// An arrow key, for the shortcut that was pressed. Shortcuts on other keys have none.
public enum ArrowKey: Equatable {
  case left, right, up, down

  /// The arrow for a macOS virtual key code (Carbon's kVK_ constants), or nil for other keys.
  public init?(keyCode: Int) {
    switch keyCode {
    case 123: self = .left
    case 124: self = .right
    case 125: self = .down
    case 126: self = .up
    default: return nil
    }
  }

  /// The virtual key code for this arrow.
  public var keyCode: Int {
    switch self {
    case .left: return 123
    case .right: return 124
    case .down: return 125
    case .up: return 126
    }
  }
}
