import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectacleFullscreenWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateAFullscreenWindowsCGRect() {
    assertCalculation(
      window: CGRect(x: 165, y: 245, width: 564, height: 384), action: .fullscreen,
      equals: CGRect(x: 0, y: 4, width: 1440, height: 873))
  }
}
