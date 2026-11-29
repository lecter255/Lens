import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectacleUpperRightWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateAWindowsCGRectInTheUpperRightCornerOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 165, y: 245, width: 564, height: 384), action: .upperRight,
      equals: CGRect(x: 720, y: 441, width: 720, height: 436))
  }

  func testPressingAgainKeepsTheWindowAtOneHalf() {
    // Other sizes come from holding the shortcut's modifiers (see ResizeSession in SpectacleCore);
    // the calculation on its own always lands on 1/2.
    assertCalculation(
      window: CGRect(x: 720, y: 441, width: 720, height: 436), action: .upperRight,
      equals: CGRect(x: 720, y: 441, width: 720, height: 436))
  }
}
