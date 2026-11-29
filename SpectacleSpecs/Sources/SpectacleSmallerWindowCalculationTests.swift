import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectacleSmallerWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateAWindowsSmallerCGRectWhenCenteredInTheScreen() {
    assertCalculation(
      window: CGRect(x: 315, y: 177, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 330, y: 192, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 330, y: 192, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 345, y: 207, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 345, y: 207, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 360, y: 222, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheTopEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 357, y: 351, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 372, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 372, y: 381, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 387, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 387, y: 411, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 402, y: 441, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheBottomEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 193, y: 4, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 208, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 208, y: 4, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 223, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 223, y: 4, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 238, y: 4, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheLeftEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 205, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 0, y: 220, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 220, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 0, y: 235, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 235, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 0, y: 250, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheRightEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 630, y: 258, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 660, y: 273, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 273, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 690, y: 288, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 288, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 720, y: 303, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheTopAndLeftEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 351, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 0, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 381, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 0, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 411, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 0, y: 441, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheTopAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 630, y: 351, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 660, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 381, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 690, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 411, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 720, y: 441, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheBottomAndLeftEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 0, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 0, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 0, y: 4, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheBottomAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 630, y: 4, width: 810, height: 526), action: .smaller,
      equals: CGRect(x: 660, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 4, width: 780, height: 496), action: .smaller,
      equals: CGRect(x: 690, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 4, width: 750, height: 466), action: .smaller,
      equals: CGRect(x: 720, y: 4, width: 720, height: 436))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheTopAndBottomEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 299, y: 4, width: 810, height: 873), action: .smaller,
      equals: CGRect(x: 314, y: 4, width: 780, height: 873))
    assertCalculation(
      window: CGRect(x: 314, y: 4, width: 780, height: 873), action: .smaller,
      equals: CGRect(x: 329, y: 4, width: 750, height: 873))
    assertCalculation(
      window: CGRect(x: 329, y: 4, width: 750, height: 873), action: .smaller,
      equals: CGRect(x: 344, y: 4, width: 720, height: 873))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstTheLeftAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 240, width: 1440, height: 536), action: .smaller,
      equals: CGRect(x: 0, y: 255, width: 1440, height: 506))
    assertCalculation(
      window: CGRect(x: 0, y: 255, width: 1440, height: 506), action: .smaller,
      equals: CGRect(x: 0, y: 270, width: 1440, height: 476))
    assertCalculation(
      window: CGRect(x: 0, y: 270, width: 1440, height: 476), action: .smaller,
      equals: CGRect(x: 0, y: 285, width: 1440, height: 446))
  }

  func testCalculateAWindowsSmallerCGRectWhenAgainstAllEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 1440, height: 873), action: .smaller,
      equals: CGRect(x: 15, y: 19, width: 1410, height: 843))
    assertCalculation(
      window: CGRect(x: 15, y: 19, width: 1410, height: 843), action: .smaller,
      equals: CGRect(x: 30, y: 34, width: 1380, height: 813))
    assertCalculation(
      window: CGRect(x: 30, y: 34, width: 1380, height: 813), action: .smaller,
      equals: CGRect(x: 45, y: 49, width: 1350, height: 783))
  }
}
