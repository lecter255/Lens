/// Picking the window to focus when moving focus left, right, up or down. Frames use a top-left
/// origin (accessibility and window-server coordinates), so "up" is a smaller y.
public enum FocusDirection: String, CaseIterable {
  case left, right, up, down
}

public enum DirectionalFocus {
  /// The index of the candidate to focus from `current` in `direction`, or nil if none lies that
  /// way. A candidate counts when its center is past the current window's center in that
  /// direction. The nearest wins, and windows that line up with the current one (overlap it across
  /// the direction of travel) are preferred over ones off to the side.
  public static func target(from current: Rect, candidates: [Rect], direction: FocusDirection) -> Int? {
    var best: (index: Int, score: Double)?
    for (index, candidate) in candidates.enumerated() where !candidate.isEmpty {
      guard let score = score(from: current, to: candidate, direction: direction) else {
        continue
      }
      if best == nil || score < best!.score {
        best = (index, score)
      }
    }
    return best?.index
  }

  /// Lower is better; nil when `candidate` is not in `direction` at all.
  static func score(from current: Rect, to candidate: Rect, direction: FocusDirection) -> Double? {
    let along: Double
    let across: Double
    switch direction {
    case .left:
      along = current.midX - candidate.midX
      across = gap(current.minY, current.maxY, candidate.minY, candidate.maxY)
    case .right:
      along = candidate.midX - current.midX
      across = gap(current.minY, current.maxY, candidate.minY, candidate.maxY)
    case .up:
      along = current.midY - candidate.midY
      across = gap(current.minX, current.maxX, candidate.minX, candidate.maxX)
    case .down:
      along = candidate.midY - current.midY
      across = gap(current.minX, current.maxX, candidate.minX, candidate.maxX)
    }
    guard along > 1 else {
      return nil
    }
    return along + across * 2
  }

  /// The distance between two ranges, or 0 if they overlap.
  static func gap(_ aMin: Double, _ aMax: Double, _ bMin: Double, _ bMax: Double) -> Double {
    if bMax < aMin {
      return aMin - bMax
    }
    if bMin > aMax {
      return bMin - aMax
    }
    return 0
  }
}
