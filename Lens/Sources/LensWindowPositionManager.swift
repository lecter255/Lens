import AppKit

/// Carries out window actions on the frontmost window: works out the screens involved, calculates
/// the new frame, moves the window and records each move in a per-application undo/redo history.
final class LensWindowPositionManager: NSObject {
  private var applicationHistories: [String: LensHistory] = [:]
  private let screenDetector: LensScreenDetector
  private let windowPositionCalculator: LensWindowPositionCalculator
  private let sharedWorkspace: NSWorkspace
  private let failureFeedback: () -> Void
  private let windowMover: LensWindowMover
  /// Grows and shrinks halves and corners while a shortcut's modifier keys stay held.
  private let resizeSessionMonitor = LensResizeSessionMonitor()

  /// Called when a resize session ends.
  var resizeSessionDidEnd: (() -> Void)? {
    get { resizeSessionMonitor.sessionDidEnd }
    set { resizeSessionMonitor.sessionDidEnd = newValue }
  }

  /// The action of a running Center Top or Center Bottom session, or nil.
  var activeCenterBandAction: WindowAction? {
    resizeSessionMonitor.activeCenterBandAction
  }

  /// Shows the snap HUD after each layout. Off by default so tests never put up windows.
  var showsSnapHUD = false

  init(
    screenDetector: LensScreenDetector,
    windowPositionCalculator: LensWindowPositionCalculator,
    sharedWorkspace: NSWorkspace,
    failureFeedback: @escaping () -> Void,
    windowMover: LensWindowMover
  ) {
    self.screenDetector = screenDetector
    self.windowPositionCalculator = windowPositionCalculator
    self.sharedWorkspace = sharedWorkspace
    self.failureFeedback = failureFeedback
    self.windowMover = windowMover
    super.init()
  }

  convenience init(
    screenDetector: LensScreenDetector,
    windowPositionCalculator: LensWindowPositionCalculator,
    sharedWorkspace: NSWorkspace
  ) {
    self.init(
      screenDetector: screenDetector,
      windowPositionCalculator: windowPositionCalculator,
      sharedWorkspace: sharedWorkspace,
      failureFeedback: { NSSound.beep() },
      windowMover: LensStandardWindowMover(
        innerWindowMover: LensQuantizedWindowMover(
          innerWindowMover: LensBestEffortWindowMover())))
  }

  /// Lays out the window. A nil window (no app has focus, or it has no windows) gives failure
  /// feedback. `keyCode` is the virtual key code when a key press asked for this, so a held-modifier
  /// press can grow or shrink the window and a Center Top or Center Bottom session can follow the
  /// arrow keys.
  func moveWindow(
    _ window: LensAccessibilityElement?, action: WindowAction, keyCode: Int? = nil,
    screens: [NSScreen] = NSScreen.screens, mainScreen: NSScreen? = NSScreen.main
  ) {
    guard let window = window else {
      failureFeedback()
      return
    }
    // During a resize session a half or corner press grows or shrinks the session's half instead of
    // moving the window, so the layout's action can differ from the one pressed. Work it out before
    // picking screens: a display shortcut that widens Center Top keeps the window on its screen.
    apply(
      resizeSessionMonitor.layout(for: action, keyCode: keyCode), to: window, screens: screens, mainScreen: mainScreen)
  }

  /// Lays out a half, corner or center band at a given size, outside any resize session (the menu bar
  /// panel's size chips).
  func moveWindow(
    _ window: LensAccessibilityElement?, action: WindowAction, fraction: Fraction,
    screens: [NSScreen] = NSScreen.screens, mainScreen: NSScreen? = NSScreen.main
  ) {
    resizeSessionMonitor.endSession()
    guard let window = window else {
      failureFeedback()
      return
    }
    apply(
      ResizeSessionTracker.Layout(action: action, fraction: fraction), to: window, screens: screens,
      mainScreen: mainScreen)
  }

  private func apply(
    _ layout: ResizeSessionTracker.Layout, to window: LensAccessibilityElement, screens: [NSScreen],
    mainScreen: NSScreen?
  ) {
    let oldRect = window.rectOfElement()
    guard !window.isSheet(), !window.isSystemDialog(), !oldRect.isNull,
      let screen = screenDetector.screens(
        for: layout.action, windowRect: oldRect, among: screens, mainScreen: mainScreen)
    else {
      failureFeedback()
      return
    }
    // The calculation and the HUD work in AppKit's bottom-left-origin coordinates; the window and its
    // history are in accessibility coordinates.
    let primaryScreenHeight = LensScreenGeometry.primaryScreenHeight(of: screens)
    let oldFrame = LensScreenGeometry.flipped(oldRect, primaryScreenHeight: primaryScreenHeight)
    let visibleFrame = screen.destination.visibleFrame
    let newFrame = windowPositionCalculator.calculateWindowRect(
      oldFrame,
      visibleFrameOfSourceScreen: screen.source.visibleFrame,
      visibleFrameOfDestinationScreen: visibleFrame,
      action: layout.action,
      fraction: layout.fraction)
    if newFrame == oldFrame {
      failureFeedback()
      return
    }
    if layout.action.isCenterBand {
      StoredCenterBandWidth.recordLastUsed(layout.fraction)
    }
    if showsSnapHUD {
      LensSnapHUD.shared.show(
        for: layout.action,
        fraction: layout.fraction,
        sessionActive: resizeSessionMonitor.isSessionActive,
        windowRect: newFrame,
        visibleFrameOfScreen: visibleFrame)
    }
    let newRect = LensScreenGeometry.flipped(newFrame, primaryScreenHeight: primaryScreenHeight)
    recordMove(of: window, from: oldRect, to: newRect)
    windowMover.moveWindowRect(newRect, visibleFrameOfScreen: visibleFrame, frontmostWindowElement: window)
  }

  /// Records a move so undo can reverse it. The grid overlay, which moves windows itself, calls this
  /// too. Both rects are in accessibility coordinates.
  func recordMove(of element: LensAccessibilityElement, from oldRect: CGRect, to newRect: CGRect) {
    guard let history = historyForCurrentApplication(), !oldRect.isNull else {
      return
    }
    if history.isEmpty {
      history.add(LensHistoryItem(accessibilityElement: element, windowRect: oldRect))
    }
    history.add(LensHistoryItem(accessibilityElement: element, windowRect: newRect))
  }

  func undoLastWindowAction(screens: [NSScreen] = NSScreen.screens, mainScreen: NSScreen? = NSScreen.main) {
    move(to: historyForCurrentApplication()?.previousHistoryItem(), screens: screens, mainScreen: mainScreen)
  }

  func redoLastWindowAction(screens: [NSScreen] = NSScreen.screens, mainScreen: NSScreen? = NSScreen.main) {
    move(to: historyForCurrentApplication()?.nextHistoryItem(), screens: screens, mainScreen: mainScreen)
  }

  private func historyForCurrentApplication() -> LensHistory? {
    guard let bundleIdentifier = sharedWorkspace.frontmostApplication?.bundleIdentifier else {
      return nil
    }
    if let history = applicationHistories[bundleIdentifier] {
      return history
    }
    let history = LensHistory()
    applicationHistories[bundleIdentifier] = history
    return history
  }

  private func move(to historyItem: LensHistoryItem?, screens: [NSScreen], mainScreen: NSScreen?) {
    resizeSessionMonitor.endSession()
    // A window that has closed since the move can't be read any more; don't try to move it. Use the
    // screen the window is going back to, not the one it is on now: undoing a move to another display
    // has to end up on the first display.
    guard let historyItem = historyItem, !historyItem.windowRect.isNull,
      !historyItem.accessibilityElement.rectOfElement().isNull,
      let screen = screenDetector.screens(
        for: nil, windowRect: historyItem.windowRect, among: screens, mainScreen: mainScreen)
    else {
      failureFeedback()
      return
    }
    windowMover.moveWindowRect(
      historyItem.windowRect,
      visibleFrameOfScreen: screen.destination.visibleFrame,
      frontmostWindowElement: historyItem.accessibilityElement)
  }
}
