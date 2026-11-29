/// Keyboard control of the menu bar panel: which key does what, how the focus ring moves around
/// the grid of tiles, and which tiles match the letters typed so far.
public enum PanelKeyboard {
  /// Tiles per row in the panel's grid.
  public static let columns = 4

  /// Every tile in the panel, in reading order: the main grid, then the row of more sizes.
  public static let tiles: [WindowAction] = LayoutGrid.tiles + LayoutGrid.moreSizes

  public enum Direction: Equatable {
    case left, right, up, down
  }

  public enum Key: Equatable {
    case move(Direction)
    case apply
    case escape
    case deleteBackward
    case type(String)
    case undo
    case redo
    case quit
    case ignore
  }

  // macOS virtual key codes (Carbon's kVK_ constants), which are the same on every layout.
  static let leftArrow = 123, rightArrow = 124, downArrow = 125, upArrow = 126
  static let returnKey = 36, keypadEnter = 76, escapeKey = 53, deleteKey = 51
  static let zKey = 6, qKey = 12

  /// What a key press means in the panel.
  ///
  /// - Parameters:
  ///   - keyCode: The virtual key code.
  ///   - characters: The characters the key types, ignoring modifiers.
  public static func key(
    keyCode: Int, characters: String, command: Bool = false, shift: Bool = false, option: Bool = false,
    control: Bool = false
  ) -> Key {
    switch keyCode {
    case leftArrow: return .move(.left)
    case rightArrow: return .move(.right)
    case upArrow: return .move(.up)
    case downArrow: return .move(.down)
    case returnKey, keypadEnter: return .apply
    case escapeKey: return .escape
    case deleteKey: return .deleteBackward
    default: break
    }
    if command {
      if keyCode == zKey {
        return shift ? .redo : .undo
      }
      if keyCode == qKey {
        return .quit
      }
      return .ignore
    }
    if control || option {
      return .ignore
    }
    let typed = characters.lowercased()
    guard typed.count == 1, let character = typed.first,
      character.isLetter || character.isNumber || character == " " || character == "%"
    else {
      return .ignore
    }
    return .type(typed)
  }

  /// Whether `action`'s name contains `filter`, ignoring case. Everything matches an empty filter.
  public static func matches(_ action: WindowAction, filter: String) -> Bool {
    let filter = filter.lowercased()
    if filter.isEmpty {
      return true
    }
    return action.shortTitle.lowercased().contains(filter) || action.title.lowercased().contains(filter)
  }

  /// Where the focus ring goes after an arrow key. With no filter it moves around the grid and
  /// stops at the edges. With a filter it steps through the matching tiles only, wrapping round.
  public static func move(from current: WindowAction?, _ direction: Direction, filter: String = "") -> WindowAction? {
    guard let first = tiles.first else {
      return nil
    }
    guard let current = current, let index = tiles.firstIndex(of: current) else {
      return tiles.first { matches($0, filter: filter) } ?? first
    }
    if !filter.isEmpty {
      let candidates = tiles.indices.filter { matches(tiles[$0], filter: filter) }
      guard !candidates.isEmpty else {
        return current
      }
      let forward = direction == .right || direction == .down
      if forward {
        return tiles[candidates.first { $0 > index } ?? candidates[0]]
      }
      return tiles[candidates.last { $0 < index } ?? candidates[candidates.count - 1]]
    }
    var next = index
    switch direction {
    case .left: next = index - 1
    case .right: next = index + 1
    case .up: next = index - columns
    case .down: next = index + columns
    }
    return tiles.indices.contains(next) ? tiles[next] : current
  }
}
