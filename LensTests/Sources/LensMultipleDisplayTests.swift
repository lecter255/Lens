import XCTest

@testable import Lens

/// Window moves with more than one display, through the real screen detector, layout calculation and
/// window movers. Only the displays and the window are simulated.
///
/// The primary display is 1440 × 900 with a 25 point menu bar. Window frames are in accessibility
/// coordinates: the origin is the primary display's top left and y grows downwards.
final class LensMultipleDisplayTests: XCTestCase {
  private let primary = FakeScreen(
    frame: NSRect(x: 0, y: 0, width: 1440, height: 900),
    visibleFrame: NSRect(x: 0, y: 0, width: 1440, height: 875))
  /// Larger than the primary display and starting 100 points below its bottom edge.
  private let right = FakeScreen(
    frame: NSRect(x: 1440, y: -100, width: 1920, height: 1080),
    visibleFrame: NSRect(x: 1440, y: -100, width: 1920, height: 1055))
  private let left = FakeScreen(
    frame: NSRect(x: -1920, y: 0, width: 1920, height: 1080),
    visibleFrame: NSRect(x: -1920, y: 0, width: 1920, height: 1055))

  private let start = CGRect(x: 100, y: 100, width: 800, height: 600)
  private var failureFeedbackCount = 0
  private var manager: LensWindowPositionManager!

  override func setUp() {
    super.setUp()
    failureFeedbackCount = 0
    manager = LensWindowPositionManager(
      screenDetector: LensScreenDetector(),
      windowPositionCalculator: LensWindowPositionCalculator(),
      sharedWorkspace: FakeWorkspace(),
      failureFeedback: { [weak self] in self?.failureFeedbackCount += 1 },
      windowMover: LensStandardWindowMover(
        innerWindowMover: LensQuantizedWindowMover(
          innerWindowMover: LensBestEffortWindowMover(primaryScreenHeight: { 900 }))))
  }

  private func move(_ window: SimulatedWindow, _ action: WindowAction, screens: [NSScreen]) {
    manager.moveFrontmostWindowElement(window, action: action.rawValue, screens: screens, mainScreen: screens.first)
  }

  func testNextDisplayCentersTheWindowThereAndThenComesBack() {
    let window = SimulatedWindow(rect: start)

    move(window, .nextDisplay, screens: [primary, right])
    XCTAssertEqual(window.rect, CGRect(x: 2000, y: 172, width: 800, height: 600))

    move(window, .nextDisplay, screens: [primary, right])
    XCTAssertEqual(window.rect, CGRect(x: 320, y: 162, width: 800, height: 600))
    XCTAssertEqual(failureFeedbackCount, 0)
  }

  func testPreviousDisplayReachesADisplayToTheLeft() {
    let window = SimulatedWindow(rect: start)

    move(window, .previousDisplay, screens: [primary, left])

    XCTAssertEqual(window.rect, CGRect(x: -1360, y: 72, width: 800, height: 600))
  }

  func testNextDisplayVisitsEveryDisplayBeforeComingBack() {
    let window = SimulatedWindow(rect: start)
    var visited: [String] = []

    for _ in 0..<3 {
      move(window, .nextDisplay, screens: [primary, right, left])
      visited.append(window.rect.minX < 0 ? "left" : window.rect.minX >= 1440 ? "right" : "primary")
    }

    XCTAssertEqual(visited, ["right", "left", "primary"])
  }

  func testAWindowTooBigForTheNextDisplayFillsIt() {
    let window = SimulatedWindow(rect: CGRect(x: 1450, y: -10, width: 1800, height: 1000))

    move(window, .nextDisplay, screens: [primary, right])

    XCTAssertEqual(window.rect, CGRect(x: 0, y: 25, width: 1440, height: 875))
  }

  func testLayoutsUseTheDisplayTheWindowIsOn() {
    let window = SimulatedWindow(rect: CGRect(x: 2000, y: 172, width: 800, height: 600))

    move(window, .leftHalf, screens: [primary, right])

    XCTAssertEqual(window.rect, CGRect(x: 1440, y: -55, width: 960, height: 1055))
  }

  func testUndoAndRedoCrossDisplays() {
    let window = SimulatedWindow(rect: start)
    move(window, .nextDisplay, screens: [primary, right])
    let moved = window.rect

    manager.undoLastWindowAction(screens: [primary, right], mainScreen: primary)
    XCTAssertEqual(window.rect, start)

    manager.redoLastWindowAction(screens: [primary, right], mainScreen: primary)
    XCTAssertEqual(window.rect, moved)
    XCTAssertEqual(failureFeedbackCount, 0)
  }

  func testDisplayMovesDoNothingWithOneDisplay() {
    let window = SimulatedWindow(rect: start)

    move(window, .nextDisplay, screens: [primary])

    XCTAssertEqual(window.rect, start)
    XCTAssertEqual(failureFeedbackCount, 1)
  }
}
