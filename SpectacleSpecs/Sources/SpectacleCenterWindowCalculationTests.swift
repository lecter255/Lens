import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectacleCenterWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateACenteredWindowsCGRect() {
    assertCalculation(
      window: CGRect(x: 165, y: 245, width: 564, height: 384), action: .center,
      equals: CGRect(x: 438, y: 249, width: 564, height: 384))
  }
}
