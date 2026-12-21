import XCTest

@testable import LensCore

final class PanelKeyboardTests: XCTestCase {
  func testKeys() {
    XCTAssertEqual(PanelKeyboard.key(keyCode: 123, characters: ""), .move(.left))
    XCTAssertEqual(PanelKeyboard.key(keyCode: 126, characters: ""), .move(.up))
    XCTAssertEqual(PanelKeyboard.key(keyCode: 36, characters: "\r"), .apply)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 76, characters: "\u{3}"), .apply)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 53, characters: "\u{1b}"), .escape)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 51, characters: "\u{7f}"), .deleteBackward)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 17, characters: "T"), .type("t"))
    XCTAssertEqual(PanelKeyboard.key(keyCode: 22, characters: "6"), .type("6"))
    XCTAssertEqual(PanelKeyboard.key(keyCode: 6, characters: "z", command: true), .undo)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 6, characters: "z", command: true, shift: true), .redo)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 12, characters: "q", command: true), .quit)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 17, characters: "t", control: true), .ignore)
    XCTAssertEqual(PanelKeyboard.key(keyCode: 48, characters: "\t"), .ignore)
  }

  func testArrowsMoveAroundTheGridAndStopAtTheEdges() {
    let tiles = PanelKeyboard.tiles
    XCTAssertEqual(PanelKeyboard.move(from: tiles[0], .right), tiles[1])
    XCTAssertEqual(PanelKeyboard.move(from: tiles[0], .down), tiles[4])
    XCTAssertEqual(PanelKeyboard.move(from: tiles[0], .left), tiles[0])
    XCTAssertEqual(PanelKeyboard.move(from: tiles[0], .up), tiles[0])
    XCTAssertEqual(PanelKeyboard.move(from: tiles[tiles.count - 1], .down), tiles[tiles.count - 1])
    XCTAssertEqual(PanelKeyboard.move(from: nil, .right), tiles[0])
  }

  func testFilterMatchesNamesIgnoringCase() {
    let thirds = PanelKeyboard.tiles.filter { PanelKeyboard.matches($0, filter: "THI") }
    XCTAssertEqual(Set(thirds), [.previousThird, .nextThird])
    XCTAssertEqual(PanelKeyboard.tiles.filter { PanelKeyboard.matches($0, filter: "") }.count, PanelKeyboard.tiles.count)
    XCTAssertTrue(PanelKeyboard.matches(.leftSixty, filter: "60"))
    XCTAssertTrue(PanelKeyboard.matches(.readingColumn, filter: "read"))
    XCTAssertFalse(PanelKeyboard.matches(.leftHalf, filter: "xyz"))
  }

  func testArrowsStepThroughMatchesWhenFiltering() {
    XCTAssertEqual(PanelKeyboard.move(from: .leftHalf, .right, filter: "thi"), .previousThird)
    XCTAssertEqual(PanelKeyboard.move(from: .previousThird, .right, filter: "thi"), .nextThird)
    XCTAssertEqual(PanelKeyboard.move(from: .nextThird, .down, filter: "thi"), .previousThird)
    XCTAssertEqual(PanelKeyboard.move(from: .previousThird, .left, filter: "thi"), .nextThird)
    XCTAssertEqual(PanelKeyboard.move(from: .leftHalf, .right, filter: "nothing"), .leftHalf)
  }

  func testEveryTileIsUnique() {
    XCTAssertEqual(Set(PanelKeyboard.tiles).count, PanelKeyboard.tiles.count)
    XCTAssertEqual(LayoutGrid.tiles.count % PanelKeyboard.columns, 0)
    XCTAssertTrue(PanelKeyboard.tiles.contains(.centerTop))
    XCTAssertTrue(PanelKeyboard.tiles.contains(.centerBottom))
  }

  func testDownFromATileWithNothingBelowStays() {
    // The last row of more sizes may be short.
    let tiles = PanelKeyboard.tiles
    let shortRow = tiles.count % PanelKeyboard.columns
    guard shortRow != 0 else {
      return
    }
    let above = tiles[tiles.count - shortRow - 1]
    XCTAssertEqual(PanelKeyboard.move(from: above, .down), above)
  }
}
