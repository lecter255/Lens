import CoreGraphics
import XCTest

@testable import Spectacle

final class SpectacleLargerWindowCalculationTests: SpectacleWindowCalculationTestCase {
  override func setUp() {
    super.setUp()
    visibleFrameSourceScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
    visibleFrameDestinationScreen = CGRect(x: 0, y: 4, width: 1440, height: 873)
  }

  func testCalculateAWindowsLargerCGRectWhenCenteredInTheScreen() {
    assertCalculation(
      window: CGRect(x: 360, y: 222, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 345, y: 207, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 345, y: 207, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 330, y: 192, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 330, y: 192, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 315, y: 177, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheTopEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 402, y: 441, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 387, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 387, y: 411, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 372, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 372, y: 381, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 357, y: 351, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheBottomEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 238, y: 4, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 223, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 223, y: 4, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 208, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 208, y: 4, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 193, y: 4, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheLeftEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 250, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 0, y: 235, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 235, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 0, y: 220, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 220, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 0, y: 205, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheRightEdgeOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 720, y: 303, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 690, y: 288, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 288, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 660, y: 273, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 273, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 630, y: 258, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheTopAndLeftEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 441, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 0, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 411, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 0, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 381, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 0, y: 351, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheTopAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 720, y: 441, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 690, y: 411, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 411, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 660, y: 381, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 381, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 630, y: 351, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheBottomAndLeftEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 3, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 0, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 0, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 0, y: 4, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 0, y: 4, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheBottomAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 720, y: 4, width: 720, height: 436), action: .larger,
      equals: CGRect(x: 690, y: 4, width: 750, height: 466))
    assertCalculation(
      window: CGRect(x: 690, y: 4, width: 750, height: 466), action: .larger,
      equals: CGRect(x: 660, y: 4, width: 780, height: 496))
    assertCalculation(
      window: CGRect(x: 660, y: 4, width: 780, height: 496), action: .larger,
      equals: CGRect(x: 630, y: 4, width: 810, height: 526))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheTopAndBottomEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 344, y: 4, width: 720, height: 873), action: .larger,
      equals: CGRect(x: 329, y: 4, width: 750, height: 873))
    assertCalculation(
      window: CGRect(x: 329, y: 4, width: 750, height: 873), action: .larger,
      equals: CGRect(x: 314, y: 4, width: 780, height: 873))
    assertCalculation(
      window: CGRect(x: 314, y: 4, width: 780, height: 873), action: .larger,
      equals: CGRect(x: 299, y: 4, width: 810, height: 873))
  }

  func testCalculateAWindowsLargerCGRectWhenAgainstTheLeftAndRightEdgesOfTheScreen() {
    assertCalculation(
      window: CGRect(x: 0, y: 285, width: 1436, height: 446), action: .larger,
      equals: CGRect(x: 0, y: 270, width: 1440, height: 476))
    assertCalculation(
      window: CGRect(x: 0, y: 270, width: 1440, height: 476), action: .larger,
      equals: CGRect(x: 0, y: 255, width: 1440, height: 506))
    assertCalculation(
      window: CGRect(x: 0, y: 255, width: 1440, height: 506), action: .larger,
      equals: CGRect(x: 0, y: 240, width: 1440, height: 536))
  }
}
