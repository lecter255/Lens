import Carbon
import XCTest

@testable import Lens

final class LensShortcutRecorderTests: XCTestCase {
  func testFunctionKeysRecordWithoutModifiers() {
    XCTAssertTrue(LensShortcutRecorder.canRecord(keyCode: kVK_F5, modifiers: []))
    XCTAssertTrue(LensShortcutRecorder.canRecord(keyCode: kVK_F20, modifiers: []))
  }

  func testOtherKeysNeedAModifier() {
    XCTAssertFalse(LensShortcutRecorder.canRecord(keyCode: kVK_ANSI_A, modifiers: []))
    XCTAssertTrue(LensShortcutRecorder.canRecord(keyCode: kVK_ANSI_A, modifiers: [.command, .option]))
  }

  func testBadgeSitsAtTheRightEdge() {
    let badge = LensShortcutRecorder.badgeRect(inBounds: NSRect(x: 0, y: 0, width: 200, height: 24))
    XCTAssertEqual(badge, NSRect(x: 183, y: 5, width: 13, height: 13))
  }
}
