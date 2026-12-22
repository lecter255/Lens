import XCTest

@testable import Lens

/// The chain of movers the app uses, on windows that don't do quite as they're told. The screen is
/// 1440 × 900 with a 25 point menu bar.
final class LensWindowMoverTests: XCTestCase {
  private let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 875)
  private let leftHalf = CGRect(x: 0, y: 25, width: 720, height: 875)

  private func move(_ window: SimulatedWindow, to rect: CGRect) {
    let mover = LensStandardWindowMover(
      innerWindowMover: LensQuantizedWindowMover(
        innerWindowMover: LensBestEffortWindowMover(primaryScreenHeight: { 900 })))
    mover.moveWindowRect(
      rect, visibleFrameOfScreen: visibleFrame, frontmostWindowElement: window,
      action: WindowAction.leftHalf.rawValue)
  }

  func testAnOrdinaryWindowGoesExactlyWhereAsked() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 500, height: 400))

    move(window, to: leftHalf)

    XCTAssertEqual(window.rect, leftHalf)
    XCTAssertEqual(window.setCount, 1)
  }

  func testAWindowThatResizesInStepsFitsInsideTheFrameAndIsCentered() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 500, height: 400))
    window.sizeStep = CGSize(width: 7, height: 18)

    move(window, to: leftHalf)

    XCTAssertEqual(window.rect.size, CGSize(width: 714, height: 864))
    XCTAssertTrue(leftHalf.contains(window.rect), "\(window.rect)")
    XCTAssertEqual(window.rect.midX, leftHalf.midX, accuracy: 1)
    XCTAssertEqual(window.rect.midY, leftHalf.midY, accuracy: 1)
  }

  func testAWindowWithAMinimumSizeIsPulledBackOntoTheScreen() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 1000, height: 400))
    window.minimumSize = CGSize(width: 1000, height: 300)

    move(window, to: CGRect(x: 720, y: 25, width: 720, height: 875))

    XCTAssertEqual(window.rect.width, 1000)
    XCTAssertEqual(window.rect.maxX, 1440)
  }

  func testAWindowThatStopsAnsweringIsNotThrownAround() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 500, height: 400))
    window.stopsAnsweringAfterMoves = 1

    move(window, to: leftHalf)

    // Only the move that was asked for: no corrections worked out from a frame nobody could read.
    XCTAssertEqual(window.setCount, 1)
    XCTAssertEqual(window.rect, leftHalf)
  }

  func testAWindowThatStopsAnsweringWhileBeingFittedIsLeftWhereItIs() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 500, height: 400))
    window.sizeStep = CGSize(width: 50, height: 50)
    window.stopsAnsweringAfterMoves = 3

    move(window, to: leftHalf)

    XCTAssertEqual(window.setCount, 3)
    XCTAssertEqual(window.rect.origin, leftHalf.origin)
  }

  func testAWindowThatNeverAnswersIsNotMoved() {
    let window = SimulatedWindow(rect: CGRect(x: 300, y: 200, width: 500, height: 400))
    window.stopsAnsweringAfterMoves = 0

    move(window, to: leftHalf)

    XCTAssertEqual(window.setCount, 0)
  }
}
