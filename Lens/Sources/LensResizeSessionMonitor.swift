import CoreGraphics
import Foundation

/// The layout to apply for one shortcut press: which action to lay out, and for halves and corners
/// what share of the screen the window should take.
@objc(LensResizeLayout)
public final class LensResizeLayout: NSObject {
  /// A `WindowAction` raw value.
  @objc public let action: String
  @objc public let fractionNumerator: Double
  @objc public let fractionDenominator: Double

  init(action: String, fraction: Fraction) {
    self.action = action
    self.fractionNumerator = fraction.numerator
    self.fractionDenominator = fraction.denominator
    super.init()
  }

  /// A layout at a size picked directly, such as from the menu bar panel's size chips.
  @objc public convenience init(action: String, fractionNumerator: Double, fractionDenominator: Double) {
    self.init(action: action, fraction: Fraction(numerator: fractionNumerator, denominator: fractionDenominator))
  }
}

/// Connects LensCore's `ResizeSessionTracker` to the keyboard: it reads which modifier keys are
/// held when a shortcut fires, and while a session is running it polls them so that letting go of
/// one ends the session.
///
/// Polling `CGEventSource.flagsState` needs no extra permission and no event tap, and only runs
/// while a session is active (at most a few seconds at a time).
@objc(LensResizeSessionMonitor)
public final class LensResizeSessionMonitor: NSObject {
  /// The modifier keys that make up shortcuts. Other flags (Caps Lock, and the numeric pad and Fn
  /// flags that arrow keys set) are ignored.
  static let shortcutModifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]

  static let pollInterval: TimeInterval = 0.05

  private var tracker = ResizeSessionTracker()
  /// Called when a running session ends, whatever ended it.
  @objc public var sessionDidEnd: (() -> Void)?
  private let modifierFlagsProvider: () -> UInt64
  private var pollTimer: Timer?

  /// Reads the modifier keys from the current login session.
  @objc public override convenience init() {
    self.init(modifierFlagsProvider: {
      CGEventSource.flagsState(.combinedSessionState).rawValue
    })
  }

  /// `modifierFlagsProvider` returns the currently held modifiers as `CGEventFlags` raw values.
  @objc public init(modifierFlagsProvider: @escaping () -> UInt64) {
    self.modifierFlagsProvider = modifierFlagsProvider
    super.init()
  }

  deinit {
    pollTimer?.invalidate()
  }

  /// Whether a resize session is running.
  @objc public var isSessionActive: Bool {
    tracker.session != nil
  }

  /// The `WindowAction` raw value of a running Center Top or Center Bottom session, or nil.
  @objc public var activeCenterBandAction: String? {
    guard let action = tracker.session?.action, action.isCenterBand else {
      return nil
    }
    return action.rawValue
  }

  /// The layout for a press of `actionName`, starting, continuing or ending a session as needed.
  /// Actions LensCore doesn't know (undo, redo) pass through at 1/2 and end any session.
  @objc(layoutForAction:)
  public func layout(forAction actionName: String) -> LensResizeLayout {
    layout(forAction: actionName, keyCode: -1)
  }

  /// The layout for a press of `actionName` on the key `keyCode` (a virtual key code, or -1 when
  /// unknown). During a Center Top or Center Bottom session the arrow keys resize or switch, whichever
  /// shortcut they belong to.
  @objc(layoutForAction:keyCode:)
  public func layout(forAction actionName: String, keyCode: Int) -> LensResizeLayout {
    guard let action = WindowAction(rawValue: actionName) else {
      endSession()
      return LensResizeLayout(action: actionName, fraction: .oneHalf)
    }
    tracker.sizes = StoredResizeSizes.current
    tracker.centerWidth = StoredCenterBandWidth.current
    let layout = tracker.layout(for: action, heldModifiers: heldModifiers(), arrow: ArrowKey(keyCode: keyCode))
    updatePolling()
    return LensResizeLayout(action: layout.action.rawValue, fraction: layout.fraction)
  }

  /// Ends the session if any of its modifiers has been released. Called by the poll timer.
  @objc public func checkModifiers() {
    tracker.modifiersChanged(heldModifiers())
    updatePolling()
  }

  @objc public func endSession() {
    tracker.endSession()
    updatePolling()
  }

  private func heldModifiers() -> UInt64 {
    modifierFlagsProvider() & Self.shortcutModifiers.rawValue
  }

  private func updatePolling() {
    if tracker.session == nil {
      let wasRunning = pollTimer != nil
      pollTimer?.invalidate()
      pollTimer = nil
      if wasRunning {
        sessionDidEnd?()
      }
    } else if pollTimer == nil {
      let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
        self?.checkModifiers()
      }
      // Keep polling while a menu is being tracked, too.
      RunLoop.main.add(timer, forMode: .common)
      pollTimer = timer
    }
  }
}

/// The resize-session sizes chosen in the settings window, read from user defaults.
enum StoredResizeSizes {
  static var current: [Fraction] {
    get {
      ResizeSizePreference.sizes(
        fromStored: UserDefaults.standard.stringArray(forKey: ResizeSizePreference.defaultsKey))
    }
    set {
      UserDefaults.standard.set(
        ResizeSizePreference.storedValue(for: newValue), forKey: ResizeSizePreference.defaultsKey)
    }
  }
}

/// The width Center Top and Center Bottom start at, from the settings window's choice and the last
/// width used, read from user defaults.
enum StoredCenterBandWidth {
  static var startWidth: CenterBandStartWidth {
    get {
      CenterBandStartWidth(storedValue: UserDefaults.standard.string(forKey: CenterBandStartWidth.defaultsKey))
    }
    set {
      UserDefaults.standard.set(newValue.rawValue, forKey: CenterBandStartWidth.defaultsKey)
    }
  }

  /// The width a new Center Top or Center Bottom starts at.
  static var current: Fraction {
    startWidth.width(lastUsed: UserDefaults.standard.string(forKey: CenterBandStartWidth.lastUsedDefaultsKey))
  }

  /// Remembers `width` for "Last width used".
  static func recordLastUsed(_ width: Fraction) {
    guard CenterBand.widths.contains(width) else {
      return
    }
    UserDefaults.standard.set(width.storedValue, forKey: CenterBandStartWidth.lastUsedDefaultsKey)
  }
}
