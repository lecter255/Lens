import CoreGraphics

/// One entry in a window's undo/redo history: the window and the frame it had, in accessibility
/// (top-left origin) coordinates.
struct LensHistoryItem {
  let accessibilityElement: LensAccessibilityElement
  let windowRect: CGRect
}

/// The undo/redo history for one application: a list of window frames, oldest first, capped at 50
/// entries, with a cursor at the current entry.
///
/// Adding an entry after undoing drops the entries ahead of the cursor, so redo never jumps to a
/// position from before the new move.
final class LensHistory {
  static let capacity = 50

  private var items: [LensHistoryItem] = []
  /// The index of the current entry. Only meaningful while `items` isn't empty.
  private var currentIndex = 0

  var isEmpty: Bool {
    items.isEmpty
  }

  func add(_ item: LensHistoryItem) {
    if !items.isEmpty {
      items.removeSubrange((currentIndex + 1)...)
    }
    items.append(item)
    if items.count > Self.capacity {
      items.removeFirst(items.count - Self.capacity)
    }
    currentIndex = items.count - 1
  }

  /// Moves the cursor forward (redo) and returns the entry there, or nil at the newest entry.
  func nextHistoryItem() -> LensHistoryItem? {
    guard currentIndex + 1 < items.count else {
      return nil
    }
    currentIndex += 1
    return items[currentIndex]
  }

  /// Moves the cursor back (undo) and returns the entry there, or nil at the oldest entry.
  func previousHistoryItem() -> LensHistoryItem? {
    guard currentIndex > 0 else {
      return nil
    }
    currentIndex -= 1
    return items[currentIndex]
  }
}
