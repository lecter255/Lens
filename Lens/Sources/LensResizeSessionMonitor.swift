import CoreGraphics
import Foundation

/// Connects LensCore's `ResizeSessionTracker` to the keyboard: it reads which modifier keys are
/// held when a shortcut fires, and while a session is running it polls them so that letting go of
/// one ends the session.
///
/// Polling `CGEventSource.flagsState` needs no extra permission and no event tap, and only runs
/// while a session is active (at most a few seconds at a time).
public final class LensResizeSessionMonitor: NSObject {
  /// The modifier keys that make up shortcuts. Other flags (Caps Lock, and the numeric pad and Fn
  /// flags that arrow keys set) are ignored.
  static let shortcutModifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]

  static let pollInterval: TimeInterval = 0.05

  private var tracker = ResizeSessionTracker()
  /// Called when a running session ends, whatever ended it.
  public var sessionDidEnd: (() -> Void)?
  private let modifierFlagsProvider: () -> UInt64
  private var pollTimer: Timer?

  /// Reads the modifier keys from the current login session.
  public override convenience init() {
    self.init(modifierFlagsProvider: {
      CGEventSource.flagsState(.combinedSessionState).rawValue
    })
  }

  /// `modifierFlagsProvider` returns the currently held modifiers as `CGEventFlags` raw values.
  public init(modifierFlagsProvider: @escaping () -> UInt64) {
    self.modifierFlagsProvider = modifierFlagsProvider
    super.init()
  }

  deinit {
    pollTimer?.invalidate()
  }

  /// Whether a resize session is running.
  public var isSessionActive: Bool {
    tracker.session != nil
  }

  /// The action of a running Center Top or Center Bottom session, or nil.
  var activeCenterBandAction: WindowAction? {
    guard let action = tracker.session?.action, action.isCenterBand else {
      return nil
    }
    return action
  }

  /// The layout for a press of `action` on the key `keyCode` (a virtual key code, or nil when it
  /// isn't a key press), starting, continuing or ending a session as needed. During a Center Top or
  /// Center Bottom session the arrow keys resize or switch, whichever shortcut they belong to.
  func layout(for action: WindowAction, keyCode: Int? = nil) -> ResizeSessionTracker.Layout {
    tracker.sizes = StoredResizeSizes.current
    tracker.centerWidth = StoredCenterBandWidth.current
    let layout = tracker.layout(
      for: action, heldModifiers: heldModifiers(), arrow: keyCode.flatMap(ArrowKey.init(keyCode:)))
    updatePolling()
    return layout
  }

  /// Ends the session if any of its modifiers has been released. Called by the poll timer.
  public func checkModifiers() {
    tracker.modifiersChanged(heldModifiers())
    updatePolling()
  }

  public func endSession() {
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
