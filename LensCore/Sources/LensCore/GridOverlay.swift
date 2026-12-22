/// The keyboard grid overlay: the screen split into 4 × 3 cells, one per letter key, so pressing two
/// letters spans the window across the cells between them.
public enum GridOverlay {
  /// The letter of each cell, row by row from the top: the left-hand keys of a QWERTY keyboard.
  public static let rows: [[Character]] = [
    ["Q", "W", "E", "R"],
    ["A", "S", "D", "F"],
    ["Z", "X", "C", "V"],
  ]

  public static var columnCount: Int { rows[0].count }
  public static var rowCount: Int { rows.count }

  public struct Cell: Equatable, Hashable {
    public var column: Int
    public var row: Int

    public init(column: Int, row: Int) {
      self.column = column
      self.row = row
    }
  }

  /// The cell for a typed letter, ignoring case, or nil if the letter isn't on the grid.
  public static func cell(for character: Character) -> Cell? {
    let upper = Character(String(character).uppercased())
    for (row, letters) in rows.enumerated() {
      if let column = letters.firstIndex(of: upper) {
        return Cell(column: column, row: row)
      }
    }
    return nil
  }

  /// The letter printed in a cell.
  public static func letter(for cell: Cell) -> Character {
    rows[cell.row][cell.column]
  }

  /// The share of the screen (top-left origin) covered by the rectangle with corners `a` and `b`.
  public static func region(from a: Cell, to b: Cell) -> Rect {
    let left = min(a.column, b.column), right = max(a.column, b.column) + 1
    let top = min(a.row, b.row), bottom = max(a.row, b.row) + 1
    return Rect(
      x: Double(left) / Double(columnCount),
      y: Double(top) / Double(rowCount),
      width: Double(right - left) / Double(columnCount),
      height: Double(bottom - top) / Double(rowCount))
  }

  /// "2 × 2 · 50% wide · 67% tall"
  public static func label(from a: Cell, to b: Cell) -> String {
    label(for: region(from: a, to: b))
  }

  /// The same for a region made of whole cells.
  public static func label(for region: Rect) -> String {
    let columns = Int((region.width * Double(columnCount)).rounded())
    let rows = Int((region.height * Double(rowCount)).rounded())
    let wide = Int((region.width * 100).rounded())
    let tall = Int((region.height * 100).rounded())
    return "\(columns) × \(rows) · \(wide)% wide · \(tall)% tall"
  }

  /// The window frame for `region` on `screen` (bottom-left origin), keeping the window gap.
  public static func frame(for region: Rect, in screen: Rect, gap: Double = 0) -> Rect {
    let half = (WindowGap.clamped(gap) / 2).floored
    guard half > 0 else {
      return CustomLayouts.frame(for: region, in: screen)
    }
    return CustomLayouts.frame(for: region, in: screen.insetBy(half)).insetBy(half)
  }
}
