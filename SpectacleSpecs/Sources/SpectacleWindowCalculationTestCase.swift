import CoreGraphics
import XCTest

@testable import Spectacle

/// The base of the window calculation tests: each subclass sets the two screens in `setUp` and
/// checks a window's frame after one or more actions.
///
/// SpectacleCore's `SpecCaseTests` reads these files too (`*WindowCalculationTests.swift`) and
/// replays every `assertCalculation` against `WindowLayout` on Linux, so keep each subclass in the
/// same plain shape: the screens assigned in `setUp`, and `assertCalculation(window:action:equals:)`
/// calls with literal `CGRect(x:y:width:height:)` values.
class SpectacleWindowCalculationTestCase: XCTestCase {
  var visibleFrameSourceScreen = CGRect.zero
  var visibleFrameDestinationScreen = CGRect.zero
  private let windowPositionCalculator = SpectacleWindowPositionCalculator()

  func assertCalculation(
    window: CGRect, action: WindowAction, equals expected: CGRect,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let result = windowPositionCalculator.calculateWindowRect(
      window,
      visibleFrameOfSourceScreen: visibleFrameSourceScreen,
      visibleFrameOfDestinationScreen: visibleFrameDestinationScreen,
      action: action.rawValue)
    XCTAssertEqual(result?.windowRect, expected, "\(action) from \(window)", file: file, line: line)
  }
}
