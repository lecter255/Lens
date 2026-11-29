import Carbon
import XCTest

@testable import Spectacle

final class SpectacleShortcutRecorderTests: XCTestCase {
  func testFunctionKeysRecordWithoutModifiers() {
    XCTAssertTrue(SpectacleShortcutRecorder.canRecord(keyCode: kVK_F5, modifiers: []))
    XCTAssertTrue(SpectacleShortcutRecorder.canRecord(keyCode: kVK_F20, modifiers: []))
  }

  func testOtherKeysNeedAModifier() {
    XCTAssertFalse(SpectacleShortcutRecorder.canRecord(keyCode: kVK_ANSI_A, modifiers: []))
    XCTAssertTrue(SpectacleShortcutRecorder.canRecord(keyCode: kVK_ANSI_A, modifiers: [.command, .option]))
  }

  func testBadgeSitsAtTheRightEdge() {
    let badge = SpectacleShortcutRecorder.badgeRect(inBounds: NSRect(x: 0, y: 0, width: 200, height: 24))
    XCTAssertEqual(badge, NSRect(x: 183, y: 5, width: 13, height: 13))
  }
}
