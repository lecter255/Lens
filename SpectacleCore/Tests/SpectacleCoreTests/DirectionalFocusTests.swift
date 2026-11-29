import SpectacleCore
import XCTest

final class DirectionalFocusTests: XCTestCase {
  // A 1440 × 900 screen: left half, top-right and bottom-right quarters.
  let left = Rect(x: 0, y: 0, width: 720, height: 900)
  let topRight = Rect(x: 720, y: 0, width: 720, height: 450)
  let bottomRight = Rect(x: 720, y: 450, width: 720, height: 450)

  func testMovesRightToTheNearestWindow() {
    let far = Rect(x: 2000, y: 0, width: 500, height: 900)
    XCTAssertEqual(DirectionalFocus.target(from: left, candidates: [far, topRight], direction: .right), 1)
  }

  func testMovesUpAndDown() {
    XCTAssertEqual(DirectionalFocus.target(from: bottomRight, candidates: [left, topRight], direction: .up), 1)
    XCTAssertEqual(DirectionalFocus.target(from: topRight, candidates: [left, bottomRight], direction: .down), 1)
  }

  func testATallWindowBesideUsIsNotAbove() {
    XCTAssertNil(DirectionalFocus.target(from: bottomRight, candidates: [left], direction: .up))
  }

  func testVisibleFractions() {
    let back = Rect(x: 0, y: 0, width: 1440, height: 900)
    let fractions = DirectionalFocus.visibleFractions(frontToBack: [left, topRight, back])
    XCTAssertEqual(fractions[0], 1)
    XCTAssertEqual(fractions[1], 1)
    XCTAssertEqual(fractions[2], 0.25, accuracy: 0.01)
  }

  func testAWindowHiddenBehindOthersIsSkipped() {
    // Two halves in front; a wide window behind both, fully hidden, with a center nearer than the
    // right half's (as on Derek's Mac).
    let rightHalf = Rect(x: 720, y: 0, width: 720, height: 900)
    let hidden = Rect(x: 300, y: 0, width: 1000, height: 900)
    let frames = [left, rightHalf, hidden]
    let fractions = DirectionalFocus.visibleFractions(frontToBack: frames)
    XCTAssertEqual(fractions[2], 0)
    let candidates = [rightHalf, hidden].enumerated().filter { fractions[$0.offset + 1] >= 0.15 }.map { $0.element }
    XCTAssertEqual(DirectionalFocus.target(from: left, candidates: candidates, direction: .right).map { candidates[$0] }, rightHalf)
  }

  func testMovesLeft() {
    XCTAssertEqual(DirectionalFocus.target(from: topRight, candidates: [bottomRight, left], direction: .left), 1)
  }

  func testNothingThatWay() {
    XCTAssertNil(DirectionalFocus.target(from: left, candidates: [topRight, bottomRight], direction: .left))
    XCTAssertNil(DirectionalFocus.target(from: left, candidates: [], direction: .right))
  }

  func testPrefersAWindowInLineOverACloserOneOffToTheSide() {
    let current = Rect(x: 0, y: 0, width: 400, height: 300)
    let inLine = Rect(x: 700, y: 0, width: 400, height: 300)
    let offToTheSide = Rect(x: 450, y: 600, width: 400, height: 300)
    XCTAssertEqual(DirectionalFocus.target(from: current, candidates: [offToTheSide, inLine], direction: .right), 1)
  }

  func testIgnoresAWindowWithTheSameCenter() {
    let stacked = Rect(x: 10, y: 10, width: 700, height: 880)
    XCTAssertNil(DirectionalFocus.target(from: left, candidates: [stacked], direction: .right))
  }
}
