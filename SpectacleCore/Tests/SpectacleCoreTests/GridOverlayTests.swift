import XCTest

@testable import SpectacleCore

final class GridOverlayTests: XCTestCase {
  func testLettersMapToCells() {
    XCTAssertEqual(GridOverlay.cell(for: "q"), GridOverlay.Cell(column: 0, row: 0))
    XCTAssertEqual(GridOverlay.cell(for: "F"), GridOverlay.Cell(column: 3, row: 1))
    XCTAssertEqual(GridOverlay.cell(for: "v"), GridOverlay.Cell(column: 3, row: 2))
    XCTAssertNil(GridOverlay.cell(for: "p"))
    XCTAssertEqual(GridOverlay.letter(for: GridOverlay.Cell(column: 1, row: 2)), "X")
  }

  func testRegionSpansBothCellsInEitherOrder() {
    let a = GridOverlay.cell(for: "a")!, w = GridOverlay.cell(for: "w")!
    let expected = Rect(x: 0, y: 0, width: 0.5, height: 2.0 / 3)
    XCTAssertEqual(GridOverlay.region(from: a, to: w), expected)
    XCTAssertEqual(GridOverlay.region(from: w, to: a), expected)
    XCTAssertEqual(GridOverlay.label(from: a, to: w), "2 × 2 · 50% wide · 67% tall")
  }

  func testOneCellAndTheWholeGrid() {
    let s = GridOverlay.cell(for: "s")!
    XCTAssertEqual(GridOverlay.region(from: s, to: s), Rect(x: 0.25, y: 1.0 / 3, width: 0.25, height: 1.0 / 3))
    let q = GridOverlay.cell(for: "q")!, v = GridOverlay.cell(for: "v")!
    XCTAssertEqual(GridOverlay.region(from: q, to: v), Rect(x: 0, y: 0, width: 1, height: 1))
  }

  func testFrameUsesTheScreenAndGap() {
    let screen = Rect(x: 0, y: 0, width: 1600, height: 900)
    let q = GridOverlay.cell(for: "q")!, v = GridOverlay.cell(for: "v")!
    XCTAssertEqual(GridOverlay.frame(for: GridOverlay.region(from: q, to: v), in: screen), screen)
    XCTAssertEqual(GridOverlay.frame(for: GridOverlay.region(from: q, to: v), in: screen, gap: 10), screen.insetBy(10))
  }
}
