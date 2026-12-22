import AppKit

@testable import Lens

// Hand-written test doubles shared by several tests, so the test target has no third-party
// dependencies.

final class FakeScreen: NSScreen {
  var fakeFrame = NSRect.zero
  var fakeVisibleFrame = NSRect.zero

  convenience init(frame: NSRect, visibleFrame: NSRect) {
    self.init()
    fakeFrame = frame
    fakeVisibleFrame = visibleFrame
  }

  override var frame: NSRect { fakeFrame }
  override var visibleFrame: NSRect { fakeVisibleFrame }
}

final class FakeWorkspace: NSWorkspace {
  override var frontmostApplication: NSRunningApplication? { .current }
}

/// A window that moves when asked to, and can behave like the awkward ones: sizes that only change
/// in steps (Terminal), a minimum size, or an app that stops answering.
final class SimulatedWindow: LensAccessibilityElement {
  private(set) var rect: CGRect
  private(set) var setCount = 0
  var sizeStep: CGSize?
  var minimumSize = CGSize.zero
  /// After this many moves the app stops answering, so its frame can't be read.
  var stopsAnsweringAfterMoves: Int?

  init(rect: CGRect) {
    self.rect = rect
    super.init(underlyingElement: nil)
  }

  override func rectOfElement() -> CGRect {
    if let limit = stopsAnsweringAfterMoves, setCount >= limit {
      return .null
    }
    return rect
  }

  override func setRectOfElement(_ rect: CGRect) {
    setCount += 1
    var size = rect.size
    if let step = sizeStep {
      // Rounds up to a whole number of steps, so the window ends up larger than asked.
      size.width = (size.width / step.width).rounded(.up) * step.width
      size.height = (size.height / step.height).rounded(.up) * step.height
    }
    size.width = max(size.width, minimumSize.width)
    size.height = max(size.height, minimumSize.height)
    self.rect = CGRect(origin: rect.origin, size: size)
  }

  override func isSheet() -> Bool { false }
  override func isSystemDialog() -> Bool { false }
}

/// Stands in for the system's hot keys. Like the real thing, it refuses keys that are already taken.
final class FakeHotKeyRegistrar: LensHotKeyRegistrar {
  var hotKeyPressed: ((UInt32) -> Void)?
  var registered: [UInt32: (keyCode: Int, modifiers: UInt)] = [:]
  var refusedKeyCodes: Set<Int> = []

  func registerHotKey(keyCode: Int, modifiers: UInt, id: UInt32) -> Bool {
    let isTaken = registered.values.contains { $0.keyCode == keyCode && $0.modifiers == modifiers }
    guard !isTaken, !refusedKeyCodes.contains(keyCode) else {
      return false
    }
    registered[id] = (keyCode, modifiers)
    return true
  }

  func unregisterHotKey(id: UInt32) -> Bool {
    registered[id] = nil
    return true
  }

  func press(keyCode: Int) {
    for (id, hotKey) in registered where hotKey.keyCode == keyCode {
      hotKeyPressed?(id)
    }
  }
}

final class RecordingStorage: NSObject, LensShortcutStorage {
  var stored: [LensShortcut] = []
  var storeCount = 0

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    stored
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
    storeCount += 1
    stored = shortcuts
  }
}
