/// Picking the window to focus when moving focus left, right, up or down. Frames use a top-left
/// origin (accessibility and window-server coordinates), so "up" is a smaller y.
public enum FocusDirection: String, CaseIterable {
  case left, right, up, down
}

public enum DirectionalFocus {
  /// The index of the candidate to focus from `current` in `direction`, or nil if none lies that
  /// way. The nearest wins, and windows that line up with the current one (overlap it across the
  /// direction of travel) are preferred over ones off to the side.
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

  /// Lower is better; nil when `candidate` is not in `direction` at all. A candidate must lie that
  /// way: its center is past ours, and it either overlaps us across the direction of travel or
  /// sits within 45° of straight ahead (so a tall window beside us doesn't count as "above").
  static func score(from current: Rect, to candidate: Rect, direction: FocusDirection) -> Double? {
    let along: Double
    let offset: Double
    let overlap: Double
    let distance: Double
    switch direction {
    case .left, .right:
      along = direction == .left ? current.midX - candidate.midX : candidate.midX - current.midX
      offset = abs(candidate.midY - current.midY)
      overlap = min(current.maxY, candidate.maxY) - max(current.minY, candidate.minY)
      distance = gap(current.minY, current.maxY, candidate.minY, candidate.maxY)
    case .up, .down:
      along = direction == .up ? current.midY - candidate.midY : candidate.midY - current.midY
      offset = abs(candidate.midX - current.midX)
      overlap = min(current.maxX, candidate.maxX) - max(current.minX, candidate.minX)
      distance = gap(current.minX, current.maxX, candidate.minX, candidate.maxX)
    }
    guard along > 1, overlap > 1 || offset <= along else {
      return nil
    }
    return along + distance * 2
  }

  /// How much of each window can be seen, from 0 to 1, given windows listed front to back: the
  /// share of points on a grid over the window that no window in front of it covers. Used to skip
  /// windows hidden behind others, which can't be the window someone means.
  public static func visibleFractions(frontToBack frames: [Rect], samples: Int = 12) -> [Double] {
    frames.enumerated().map { index, frame in
      guard !frame.isEmpty, samples > 0 else {
        return 0
      }
      var visible = 0
      for row in 0..<samples {
        for column in 0..<samples {
          let x = frame.minX + (Double(column) + 0.5) * frame.width / Double(samples)
          let y = frame.minY + (Double(row) + 0.5) * frame.height / Double(samples)
          let covered = frames[..<index].contains { front in
            x >= front.minX && x < front.maxX && y >= front.minY && y < front.maxY
          }
          if !covered {
            visible += 1
          }
        }
      }
      return Double(visible) / Double(samples * samples)
    }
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
