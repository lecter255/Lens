import CoreGraphics
import Foundation

/// One entry in a window's undo/redo history: the window and the frame it had, in accessibility
/// (top-left origin) coordinates.
@objc(LensHistoryItem)
final class LensHistoryItem: NSObject {
  @objc var accessibilityElement: LensAccessibilityElement
  @objc var windowRect: CGRect
  @objc var nextHistoryItem: LensHistoryItem?
  @objc weak var previousHistoryItem: LensHistoryItem?

  @objc init(accessibilityElement: LensAccessibilityElement, windowRect: CGRect) {
    self.accessibilityElement = accessibilityElement
    self.windowRect = windowRect
    super.init()
  }

  @objc(historyItemFromAccessibilityElement:windowRect:)
  static func historyItem(
    from accessibilityElement: LensAccessibilityElement, windowRect: CGRect
  ) -> LensHistoryItem {
    LensHistoryItem(accessibilityElement: accessibilityElement, windowRect: windowRect)
  }
}

/// The undo/redo history for one application: a doubly linked list of window frames, capped at 50
/// entries, with a cursor at the current entry.
///
/// Each item holds its next item strongly and its previous item weakly, so the list is owned from
/// the oldest entry (`lastHistoryItem`) forward. Adding an item after undoing inserts it after the
/// cursor; the entries that were ahead of the cursor stay linked after it.
@objc(LensHistory)
final class LensHistory: NSObject {
  static let capacity = 50

  private var lastHistoryItem: LensHistoryItem?
  private var currentHistoryItem: LensHistoryItem?
  private var size = 0

  @objc(addHistoryItem:)
  func add(_ historyItem: LensHistoryItem) {
    if isEmpty() {
      currentHistoryItem = historyItem
      lastHistoryItem = historyItem
    } else {
      historyItem.previousHistoryItem = currentHistoryItem
      currentHistoryItem?.nextHistoryItem?.previousHistoryItem = historyItem
      currentHistoryItem?.nextHistoryItem = historyItem
      if historyItem.previousHistoryItem == nil {
        lastHistoryItem = historyItem
      }
      currentHistoryItem = historyItem
    }
    size += 1
    if size > Self.capacity {
      lastHistoryItem?.nextHistoryItem?.previousHistoryItem = nil
      lastHistoryItem = lastHistoryItem?.nextHistoryItem
      size -= 1
    }
  }

  /// Moves the cursor forward (redo) and returns the item there, or nil at the newest entry.
  @objc func nextHistoryItem() -> LensHistoryItem? {
    guard let historyItem = currentHistoryItem?.nextHistoryItem else { return nil }
    currentHistoryItem = historyItem
    size += 1
    return historyItem
  }

  /// Moves the cursor back (undo) and returns the item there, or nil at the oldest entry.
  @objc func previousHistoryItem() -> LensHistoryItem? {
    guard let historyItem = currentHistoryItem?.previousHistoryItem else { return nil }
    currentHistoryItem = historyItem
    size -= 1
    return historyItem
  }

  @objc func isEmpty() -> Bool {
    size == 0
  }
}
