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

  /// A recorder that counts how often it turns system shortcuts off without turning them back on.
  private func makeRecorder(systemShortcutsOff: UnsafeMutablePointer<Int>) -> LensShortcutRecorder {
    let recorder = LensShortcutRecorder(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    recorder.disableSystemShortcuts = {
      systemShortcutsOff.pointee += 1
      return UnsafeMutableRawPointer(systemShortcutsOff)
    }
    recorder.restoreSystemShortcuts = { _ in systemShortcutsOff.pointee -= 1 }
    return recorder
  }

  func testClickingTwiceStillTurnsSystemShortcutsBackOn() {
    let off = UnsafeMutablePointer<Int>.allocate(capacity: 1)
    off.initialize(to: 0)
    defer { off.deallocate() }
    let recorder = makeRecorder(systemShortcutsOff: off)

    recorder.startRecording()
    recorder.startRecording()
    XCTAssertEqual(off.pointee, 1)

    recorder.stopRecording()
    XCTAssertEqual(off.pointee, 0)
    XCTAssertFalse(recorder.isRecording)
  }

  func testLeavingTheWindowStopsRecording() {
    let off = UnsafeMutablePointer<Int>.allocate(capacity: 1)
    off.initialize(to: 0)
    defer { off.deallocate() }
    let recorder = makeRecorder(systemShortcutsOff: off)
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.contentView?.addSubview(recorder)

    recorder.startRecording()
    NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
    XCTAssertEqual(off.pointee, 0)

    recorder.startRecording()
    recorder.removeFromSuperview()
    XCTAssertEqual(off.pointee, 0)
    XCTAssertFalse(recorder.isRecording)
  }
}
