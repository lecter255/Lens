import XCTest

@testable import Lens

final class LensHistoryTests: XCTestCase {
  private let window = SimulatedWindow(rect: .zero)
  private var history = LensHistory()

  override func setUp() {
    super.setUp()
    history = LensHistory()
  }

  private func add(_ positions: Int...) {
    for position in positions {
      history.add(LensHistoryItem(
        accessibilityElement: window, windowRect: CGRect(x: position, y: 0, width: 10, height: 10)))
    }
  }

  private func undo() -> Int? {
    history.previousHistoryItem().map { Int($0.windowRect.minX) }
  }

  private func redo() -> Int? {
    history.nextHistoryItem().map { Int($0.windowRect.minX) }
  }

  func testAnEmptyHistoryHasNothingToUndoOrRedo() {
    XCTAssertTrue(history.isEmpty)
    XCTAssertNil(undo())
    XCTAssertNil(redo())
  }

  func testUndoAndRedoWalkTheMovesAndStopAtTheEnds() {
    add(1, 2, 3)

    XCTAssertFalse(history.isEmpty)
    XCTAssertNil(redo())
    XCTAssertEqual(undo(), 2)
    XCTAssertEqual(undo(), 1)
    XCTAssertNil(undo())
    XCTAssertEqual(redo(), 2)
    XCTAssertEqual(redo(), 3)
    XCTAssertNil(redo())
  }

  func testANewMoveAfterUndoDropsTheMovesThatWereUndone() {
    add(1, 2, 3)
    _ = undo()
    _ = undo()

    add(4)

    XCTAssertNil(redo())
    XCTAssertEqual(undo(), 1)
    XCTAssertEqual(redo(), 4)
  }

  func testOnlyTheNewestEntriesAreKept() {
    for position in 1...(LensHistory.capacity + 10) {
      add(position)
    }

    var undone: [Int] = []
    while let position = undo() {
      undone.append(position)
    }

    XCTAssertEqual(undone.count, LensHistory.capacity - 1)
    XCTAssertEqual(undone.last, 11)
  }
}
