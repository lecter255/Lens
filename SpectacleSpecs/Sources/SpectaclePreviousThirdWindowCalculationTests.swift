import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectaclePreviousThirdWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateAWindowsCGRectInTheFirstHorizontalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 165, y: 245, width: 564, height: 384), action: .previousThird,
      equals: CGRect(x: 0, y: 4, width: 480, height: 873))
  }

  func testCalculateAWindowsCGRectInTheLastVerticalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 480, height: 873), action: .previousThird,
      equals: CGRect(x: 0, y: 4, width: 1440, height: 291))
  }

  func testCalculateAWindowsCGRectInTheSecondVerticalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 1440, height: 291), action: .previousThird,
      equals: CGRect(x: 0, y: 295, width: 1440, height: 291))
  }

  func testCalculateAWindowsCGRectInTheFirstVerticalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 295, width: 1440, height: 291), action: .previousThird,
      equals: CGRect(x: 0, y: 586, width: 1440, height: 291))
  }

  func testCalculateAWindowsCGRectInTheLastHorizontalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 586, width: 1440, height: 291), action: .previousThird,
      equals: CGRect(x: 960, y: 4, width: 480, height: 873))
  }

  func testCalculateAWindowsCGRectInTheSecondHorizontalThirdOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 960, y: 4, width: 480, height: 873), action: .previousThird,
      equals: CGRect(x: 480, y: 4, width: 480, height: 873))
  }
}
