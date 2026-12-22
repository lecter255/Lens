import Carbon
import XCTest

@testable import Lens

final class LensResizeSessionMonitorTests: XCTestCase {
  private let held = CGEventFlags([.maskControl, .maskCommand]).rawValue
  private var modifiers: UInt64 = 0
  private var endCount = 0
  private var monitor: LensResizeSessionMonitor!

  override func setUp() {
    super.setUp()
    modifiers = held
    endCount = 0
    monitor = LensResizeSessionMonitor(modifierFlagsProvider: { [unowned self] in self.modifiers })
    monitor.sessionDidEnd = { [unowned self] in self.endCount += 1 }
  }

  override func tearDown() {
    monitor.sessionDidEnd = nil
    monitor.endSession()
    super.tearDown()
  }

  func testASessionLastsUntilAModifierIsReleased() {
    _ = monitor.layout(for: .leftHalf)
    monitor.checkModifiers()
    XCTAssertTrue(monitor.isSessionActive)
    XCTAssertEqual(endCount, 0)

    modifiers = CGEventFlags.maskCommand.rawValue
    monitor.checkModifiers()

    XCTAssertFalse(monitor.isSessionActive)
    XCTAssertEqual(endCount, 1)
  }

  func testOtherFlagsDoNotMatter() {
    modifiers = held | CGEventFlags.maskAlphaShift.rawValue | CGEventFlags.maskNumericPad.rawValue
    _ = monitor.layout(for: .leftHalf)

    modifiers = held
    monitor.checkModifiers()

    XCTAssertTrue(monitor.isSessionActive)
  }

  func testTheArrowKeysDriveACenterTopSessionWhateverShortcutTheyBelongTo() {
    _ = monitor.layout(for: .centerTop, keyCode: kVK_UpArrow)
    XCTAssertEqual(monitor.activeCenterBandAction, .centerTop)

    // Ctrl+Cmd+Left is Top Left's shortcut, but during the session it narrows Center Top.
    let layout = monitor.layout(for: .upperLeft, keyCode: kVK_LeftArrow)
    XCTAssertEqual(layout.action, .centerTop)

    _ = monitor.layout(for: .centerBottom, keyCode: kVK_DownArrow)
    XCTAssertEqual(monitor.activeCenterBandAction, .centerBottom)
  }

  func testNoSessionStartsWithoutModifiers() {
    modifiers = 0

    _ = monitor.layout(for: .leftHalf)

    XCTAssertFalse(monitor.isSessionActive)
  }
}
