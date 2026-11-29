import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectaclePreviousDisplayWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 1440, y: 4, width: 1440, height: 873)
  }

  func testCalculateACenteredWindowsCGRectInThePreviousDisplay() {
    assertCalculation(
      window: CGRect(x: 165, y: 245, width: 564, height: 384), action: .previousDisplay,
      equals: CGRect(x: 1878, y: 249, width: 564, height: 384))
  }
}
