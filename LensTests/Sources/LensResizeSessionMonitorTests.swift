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
    _ = monitor.layout(forAction: WindowAction.leftHalf.rawValue)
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
    _ = monitor.layout(forAction: WindowAction.leftHalf.rawValue)

    modifiers = held
    monitor.checkModifiers()

    XCTAssertTrue(monitor.isSessionActive)
  }

  func testTheArrowKeysDriveACenterTopSessionWhateverShortcutTheyBelongTo() {
    _ = monitor.layout(forAction: WindowAction.centerTop.rawValue, keyCode: kVK_UpArrow)
    XCTAssertEqual(monitor.activeCenterBandAction, WindowAction.centerTop.rawValue)

    // Ctrl+Cmd+Left is Top Left's shortcut, but during the session it narrows Center Top.
    let layout = monitor.layout(forAction: WindowAction.upperLeft.rawValue, keyCode: kVK_LeftArrow)
    XCTAssertEqual(layout.action, WindowAction.centerTop.rawValue)

    _ = monitor.layout(forAction: WindowAction.centerBottom.rawValue, keyCode: kVK_DownArrow)
    XCTAssertEqual(monitor.activeCenterBandAction, WindowAction.centerBottom.rawValue)
  }

  func testNoSessionStartsWithoutModifiers() {
    modifiers = 0

    _ = monitor.layout(forAction: WindowAction.leftHalf.rawValue)

    XCTAssertFalse(monitor.isSessionActive)
  }
}
