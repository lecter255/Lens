import AppKit
import XCTest

@testable import Spectacle

// Hand-written test doubles, so the test target has no third-party dependencies.

private final class FakeScreen: NSScreen {
  var fakeFrame = NSRect.zero
  var fakeVisibleFrame = NSRect.zero

  override var frame: NSRect { fakeFrame }
  override var visibleFrame: NSRect { fakeVisibleFrame }
}

private final class FakeWorkspace: NSWorkspace {
  override var frontmostApplication: NSRunningApplication? { .current }
}

private final class FakeScreenDetector: SpectacleScreenDetector {
  var result: SpectacleScreenDetectionResult?

  override func screen(
    withAction action: String,
    frontmostWindowElement: SpectacleAccessibilityElement?,
    screens: [NSScreen],
    mainScreen: NSScreen?
  ) -> SpectacleScreenDetectionResult? {
    result
  }
}

private final class FakeWindowPositionCalculator: SpectacleWindowPositionCalculator {
  /// When true the calculator echoes back the rect it was given, simulating a no-op calculation.
  var returnsInputRect = false
  var resultRect = CGRect.zero
  var calculationCount = 0

  override func calculateWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfSourceScreen: CGRect,
    visibleFrameOfDestinationScreen: CGRect,
    action: String,
    fractionNumerator: Double,
    fractionDenominator: Double
  ) -> SpectacleWindowPositionCalculationResult? {
    calculationCount += 1
    return SpectacleWindowPositionCalculationResult(
      action: action, windowRect: returnsInputRect ? windowRect : resultRect)
  }
}

private final class FakeAccessibilityElement: SpectacleAccessibilityElement {
  var fakeRect = CGRect.zero
  var fakeIsSheet = false
  var fakeIsSystemDialog = false
  var rectOfElementCount = 0
  var isSheetCount = 0
  var isSystemDialogCount = 0
  var setRectOfElementCount = 0

  override func rectOfElement() -> CGRect {
    rectOfElementCount += 1
    return fakeRect
  }

  override func setRectOfElement(_ rect: CGRect) {
    setRectOfElementCount += 1
  }

  override func isSheet() -> Bool {
    isSheetCount += 1
    return fakeIsSheet
  }

  override func isSystemDialog() -> Bool {
    isSystemDialogCount += 1
    return fakeIsSystemDialog
  }
}

private final class RecordingWindowMover: SpectacleWindowMover {
  var moveCount = 0
  var lastWindowRect = CGRect.null

  func moveWindowRect(
    _ windowRect: CGRect,
    frameOfScreen: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: SpectacleAccessibilityElement,
    action: String
  ) {
    moveCount += 1
    lastWindowRect = windowRect
  }
}

final class SpectacleWindowPositionManagerTests: XCTestCase {
  private var screen: FakeScreen!
  private var screenDetector: FakeScreenDetector!
  private var windowPositionCalculator: FakeWindowPositionCalculator!
  private var windowMover: RecordingWindowMover!
  private var accessibilityElement: FakeAccessibilityElement!
  private var windowPositionManager: SpectacleWindowPositionManager!
  private var failureFeedbackCount = 0

  override func setUp() {
    super.setUp()
    screen = FakeScreen()
    screen.fakeFrame = NSRect(x: 0, y: 0, width: 1440, height: 900)
    screen.fakeVisibleFrame = NSRect(x: 0, y: 4, width: 1440, height: 873)
    screenDetector = FakeScreenDetector()
    screenDetector.result = SpectacleScreenDetectionResult(sourceScreen: screen, destinationScreen: screen)
    windowPositionCalculator = FakeWindowPositionCalculator()
    windowMover = RecordingWindowMover()
    accessibilityElement = FakeAccessibilityElement()
    accessibilityElement.fakeRect = CGRect(x: 165, y: 245, width: 564, height: 384)
    failureFeedbackCount = 0
    windowPositionManager = SpectacleWindowPositionManager(
      screenDetector: screenDetector,
      windowPositionCalculator: windowPositionCalculator,
      sharedWorkspace: FakeWorkspace(),
      failureFeedback: { [weak self] in self?.failureFeedbackCount += 1 },
      windowMover: windowMover)
  }

  private func move(_ action: WindowAction) {
    windowPositionManager.moveFrontmostWindowElement(
      accessibilityElement, action: action.rawValue, screens: [screen], mainScreen: screen)
  }

  func testDoNothingIfTheFrontmostWindowIsASheet() {
    accessibilityElement.fakeIsSheet = true

    move(.center)

    XCTAssertEqual(accessibilityElement.rectOfElementCount, 1)
    XCTAssertEqual(accessibilityElement.isSheetCount, 1)
    XCTAssertEqual(accessibilityElement.isSystemDialogCount, 0)
    XCTAssertEqual(windowPositionCalculator.calculationCount, 0)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testDoNothingIfTheFrontmostWindowIsASystemDialog() {
    accessibilityElement.fakeIsSystemDialog = true

    move(.center)

    XCTAssertEqual(accessibilityElement.rectOfElementCount, 1)
    XCTAssertEqual(accessibilityElement.isSheetCount, 1)
    XCTAssertEqual(accessibilityElement.isSystemDialogCount, 1)
    XCTAssertEqual(windowPositionCalculator.calculationCount, 0)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testDoNothingIfTheFrontmostWindowRectIsUnavailable() {
    accessibilityElement.fakeRect = .null

    move(.center)

    XCTAssertEqual(accessibilityElement.rectOfElementCount, 1)
    XCTAssertEqual(windowPositionCalculator.calculationCount, 0)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testDoNothingIfThereIsNoFrontmostWindow() {
    windowPositionManager.moveFrontmostWindowElement(
      nil, action: WindowAction.center.rawValue, screens: [screen], mainScreen: screen)

    XCTAssertEqual(windowPositionCalculator.calculationCount, 0)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testDoNothingIfScreenDetectionFails() {
    screenDetector.result = nil

    move(.center)

    XCTAssertEqual(windowPositionCalculator.calculationCount, 0)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testDoNothingIfTheWindowPositionCalculationReturnsTheSameResults() {
    windowPositionCalculator.returnsInputRect = true

    move(.center)

    XCTAssertEqual(windowPositionCalculator.calculationCount, 1)
    XCTAssertEqual(windowMover.moveCount, 0)
    XCTAssertEqual(accessibilityElement.setRectOfElementCount, 0)
    XCTAssertEqual(failureFeedbackCount, 1)
  }

  func testMoveTheWindowWhenTheWindowPositionCalculationReturnsANewRect() {
    windowPositionCalculator.resultRect = CGRect(x: 0, y: 4, width: 720, height: 873)

    move(.leftHalf)

    XCTAssertEqual(windowPositionCalculator.calculationCount, 1)
    XCTAssertEqual(windowMover.moveCount, 1)
    XCTAssertEqual(failureFeedbackCount, 0)
  }

  func testUndoMovesTheWindowBackToWhereItWas() {
    windowPositionCalculator.resultRect = CGRect(x: 0, y: 4, width: 720, height: 873)
    move(.leftHalf)

    windowPositionManager.undoLastWindowAction()

    XCTAssertEqual(windowMover.moveCount, 2)
    XCTAssertEqual(windowMover.lastWindowRect, CGRect(x: 165, y: 245, width: 564, height: 384))
    XCTAssertEqual(failureFeedbackCount, 0)
  }
}
