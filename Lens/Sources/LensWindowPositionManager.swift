import AppKit

/// Carries out window actions on the frontmost window: works out the screens involved, calculates
/// the new frame, moves the window and records each move in a per-application undo/redo history.
@objc(LensWindowPositionManager)
final class LensWindowPositionManager: NSObject {
  static let undoAction = "LensWindowActionUndo"
  static let redoAction = "LensWindowActionRedo"

  private var applicationHistories: [String: LensHistory] = [:]
  private let screenDetector: LensScreenDetector
  private let windowPositionCalculator: LensWindowPositionCalculator
  private let sharedWorkspace: NSWorkspace
  private let failureFeedback: () -> Void
  private let windowMover: LensWindowMover
  /// Grows and shrinks halves and corners while a shortcut's modifier keys stay held.
  private let resizeSessionMonitor = LensResizeSessionMonitor()

  /// Called when a resize session ends.
  @objc var resizeSessionDidEnd: (() -> Void)? {
    get { resizeSessionMonitor.sessionDidEnd }
    set { resizeSessionMonitor.sessionDidEnd = newValue }
  }

  /// The `WindowAction` raw value of a running Center Top or Center Bottom session, or nil.
  @objc var activeCenterBandAction: String? {
    resizeSessionMonitor.activeCenterBandAction
  }

  /// Shows the snap HUD after each layout. Off by default so tests never put up windows.
  @objc var showsSnapHUD = false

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

  @objc(initWithScreenDetector:windowPositionCalculator:sharedWorkspace:)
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

  /// Performs `action` (a `WindowAction` raw value) on the window, including undo and
  /// redo. A nil window (no app has focus, or it has no windows) gives failure feedback.
  @objc(moveFrontmostWindowElement:action:)
  func moveFrontmostWindowElement(_ frontmostWindowElement: LensAccessibilityElement?, action: String) {
    moveFrontmostWindowElement(frontmostWindowElement, action: action, keyCode: -1)
  }

  /// Performs `action` for a shortcut on the key `keyCode` (a virtual key code, or -1 when it
  /// isn't a key press), so a Center Top or Center Bottom session can follow the arrow keys.
  @objc(moveFrontmostWindowElement:action:keyCode:)
  func moveFrontmostWindowElement(
    _ frontmostWindowElement: LensAccessibilityElement?, action: String, keyCode: Int
  ) {
    if action == Self.undoAction || action == Self.redoAction {
      resizeSessionMonitor.endSession()
    }
    if action == Self.undoAction {
      undoLastWindowAction()
    } else if action == Self.redoAction {
      redoLastWindowAction()
    } else {
      moveFrontmostWindowElement(
        frontmostWindowElement, action: action, screens: NSScreen.screens, mainScreen: NSScreen.main,
        keyCode: keyCode)
    }
  }

  /// Lays out a half or corner at a given size, outside any resize session (the menu bar panel's
  /// size chips).
  @objc(moveFrontmostWindowElement:action:fractionNumerator:fractionDenominator:)
  func moveFrontmostWindowElement(
    _ frontmostWindowElement: LensAccessibilityElement?,
    action: String,
    fractionNumerator: Double,
    fractionDenominator: Double
  ) {
    resizeSessionMonitor.endSession()
    let layout = LensResizeLayout(
      action: action, fractionNumerator: fractionNumerator, fractionDenominator: fractionDenominator)
    moveFrontmostWindowElement(
      frontmostWindowElement, action: action, screens: NSScreen.screens, mainScreen: NSScreen.main, layout: layout)
  }

  /// A nil layout asks the resize session monitor, so a held-modifier press can grow or shrink.
  func moveFrontmostWindowElement(
    _ frontmostWindowElement: LensAccessibilityElement?,
    action: String,
    screens: [NSScreen],
    mainScreen: NSScreen?,
    layout: LensResizeLayout? = nil,
    keyCode: Int = -1
  ) {
    guard let frontmostWindowElement = frontmostWindowElement else {
      failureFeedback()
      return
    }
    // During a resize session a half or corner press grows or shrinks the session's half instead of
    // moving the window, so the layout's action can differ from the one pressed. Work it out before
    // picking screens: a display shortcut that widens Center Top keeps the window on its screen.
    let layout = layout ?? resizeSessionMonitor.layout(forAction: action, keyCode: keyCode)
    var frontmostWindowRect = frontmostWindowElement.rectOfElement()
    let screenDetectionResult = screenDetector.screen(
      withAction: layout.action, windowRect: frontmostWindowRect, screens: screens,
      mainScreen: mainScreen)
    var visibleFrameOfDestinationScreen = CGRect.null
    var visibleFrameOfSourceScreen = CGRect.null
    if let destinationScreen = screenDetectionResult?.destinationScreen,
      let sourceScreen = screenDetectionResult?.sourceScreen
    {
      visibleFrameOfDestinationScreen = destinationScreen.visibleFrame
      visibleFrameOfSourceScreen = sourceScreen.visibleFrame
    }
    let history = historyForCurrentApplication()
    let primaryScreenHeight = LensScreenGeometry.primaryScreenHeight(of: screens)
    if frontmostWindowElement.isSheet()
      || frontmostWindowElement.isSystemDialog()
      || frontmostWindowRect.isNull
      || visibleFrameOfDestinationScreen.isNull
      || visibleFrameOfSourceScreen.isNull
    {
      failureFeedback()
      return
    }
    if let history = history, history.isEmpty {
      history.add(LensHistoryItem(accessibilityElement: frontmostWindowElement, windowRect: frontmostWindowRect))
    }
    frontmostWindowRect = LensScreenGeometry.flipped(
      frontmostWindowRect, primaryScreenHeight: primaryScreenHeight)
    let previousFrontmostWindowRect = frontmostWindowRect
    guard
      let windowPositionCalculationResult = windowPositionCalculator.calculateWindowRect(
        frontmostWindowRect,
        visibleFrameOfSourceScreen: visibleFrameOfSourceScreen,
        visibleFrameOfDestinationScreen: visibleFrameOfDestinationScreen,
        action: layout.action,
        fractionNumerator: layout.fractionNumerator,
        fractionDenominator: layout.fractionDenominator)
    else {
      failureFeedback()
      return
    }
    frontmostWindowRect = windowPositionCalculationResult.windowRect
    if previousFrontmostWindowRect == frontmostWindowRect {
      failureFeedback()
      return
    }
    if let centerBand = WindowAction(rawValue: layout.action), centerBand.isCenterBand {
      StoredCenterBandWidth.recordLastUsed(
        Fraction(numerator: layout.fractionNumerator, denominator: layout.fractionDenominator))
    }
    if showsSnapHUD {
      // Both rects are in AppKit's bottom-left-origin coordinates here, before the window rect is
      // converted back for the accessibility API.
      LensSnapHUD.shared.show(
        forAction: layout.action,
        fractionNumerator: layout.fractionNumerator,
        fractionDenominator: layout.fractionDenominator,
        sessionActive: resizeSessionMonitor.isSessionActive,
        windowRect: frontmostWindowRect,
        visibleFrameOfScreen: visibleFrameOfDestinationScreen)
    }
    frontmostWindowRect = LensScreenGeometry.flipped(
      frontmostWindowRect, primaryScreenHeight: primaryScreenHeight)
    history?.add(LensHistoryItem(accessibilityElement: frontmostWindowElement, windowRect: frontmostWindowRect))
    windowMover.moveWindowRect(
      frontmostWindowRect,
      visibleFrameOfScreen: visibleFrameOfDestinationScreen,
      frontmostWindowElement: frontmostWindowElement,
      action: windowPositionCalculationResult.action)
  }

  /// Records a move made outside the usual actions (the grid overlay) so undo can reverse it.
  /// Both rects are in accessibility coordinates.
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
    moveWithHistoryItem(
      historyForCurrentApplication()?.previousHistoryItem(),
      action: Self.undoAction, screens: screens, mainScreen: mainScreen)
  }

  func redoLastWindowAction(screens: [NSScreen] = NSScreen.screens, mainScreen: NSScreen? = NSScreen.main) {
    moveWithHistoryItem(
      historyForCurrentApplication()?.nextHistoryItem(),
      action: Self.redoAction, screens: screens, mainScreen: mainScreen)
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

  private func moveWithHistoryItem(
    _ historyItem: LensHistoryItem?, action: String, screens: [NSScreen], mainScreen: NSScreen?
  ) {
    // A window that has closed since the move can't be read any more; don't try to move it.
    guard let historyItem = historyItem, !historyItem.windowRect.isNull,
      !historyItem.accessibilityElement.rectOfElement().isNull
    else {
      failureFeedback()
      return
    }
    // The screen the window is going back to, not the one it is on now: undoing a move to another
    // display has to end up on the first display.
    let screenDetectionResult = screenDetector.screen(
      withAction: action, windowRect: historyItem.windowRect, screens: screens,
      mainScreen: mainScreen)
    guard let visibleFrameOfScreen = screenDetectionResult?.destinationScreen?.visibleFrame else {
      failureFeedback()
      return
    }
    windowMover.moveWindowRect(
      historyItem.windowRect,
      visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: historyItem.accessibilityElement,
      action: action)
  }
}
