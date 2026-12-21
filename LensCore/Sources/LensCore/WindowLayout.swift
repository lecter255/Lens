/// Calculates where a window should go for a given action.
///
/// This is a direct port of the JavaScript calculations that used to be bundled with the app
/// (`Lens/Resources/Window Position Calculations/`), and must produce identical frames: the
/// tests replay every case from the app's XCTest calculation specs.
public enum WindowLayout {
  /// The frame for `window` after performing `action`.
  ///
  /// - Parameters:
  ///   - window: The window's current frame, in the same coordinate space as the screens.
  ///   - sourceScreen: The visible frame of the screen the window is on now.
  ///   - destinationScreen: The visible frame of the screen the window should end up on. The same
  ///     as `sourceScreen` except for the next and previous display actions.
  ///   - fraction: For halves and corners, the share of the screen the window takes along the
  ///     action's axis (its width for left, right and the corners; its height for top and bottom).
  ///     For Center Top and Center Bottom, the window's width (see `CenterBand.widths`).
  ///     A plain press is 1/2; `ResizeSession` picks other sizes while the modifiers stay held.
  ///     Ignored by every other action.
  ///   - gap: Points of space between snapped windows and around the screen's edges. Only applies
  ///     to actions where `usesWindowGap` is true.
  ///   - customRegions: The regions of the custom layouts, from `CustomLayouts`.
  public static func frame(
    for action: WindowAction,
    window: Rect,
    sourceScreen: Rect,
    destinationScreen screen: Rect,
    fraction: Fraction = .oneHalf,
    gap: Double = 0,
    customRegions: [Rect] = CustomLayouts.defaultRegions
  ) -> Rect {
    // Half the gap comes off the screen and half off each window, so windows end up a whole gap
    // apart from each other and from the screen's edges.
    let half = (WindowGap.clamped(gap) / 2).floored
    guard half > 0, action.usesWindowGap else {
      return frameWithoutGap(
        for: action, window: window, sourceScreen: sourceScreen, destinationScreen: screen, fraction: fraction,
        customRegions: customRegions)
    }
    return frameWithoutGap(
      for: action, window: window, sourceScreen: sourceScreen, destinationScreen: screen.insetBy(half),
      fraction: fraction, customRegions: customRegions
    ).insetBy(half)
  }

  static func frameWithoutGap(
    for action: WindowAction,
    window: Rect,
    sourceScreen: Rect,
    destinationScreen screen: Rect,
    fraction: Fraction,
    customRegions: [Rect]
  ) -> Rect {
    if let region = action.region(customRegions: customRegions) {
      return CustomLayouts.frame(for: region, in: screen)
    }
    switch action {
    case .center:
      return centered(window, in: screen)
    case .fullscreen:
      return screen
    case .leftHalf:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        return rect
      }
    case .rightHalf:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.x = screen.x + screen.width - rect.width
        return rect
      }
    case .topHalf:
      return place(fraction) { fraction in
        var rect = screen
        rect.height = fraction.of(screen.height)
        rect.y = screen.y + screen.height - rect.height
        return rect
      }
    case .bottomHalf:
      return place(fraction) { fraction in
        var rect = screen
        rect.height = fraction.of(screen.height)
        return rect
      }
    case .centerTop, .centerBottom:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.x = screen.x + ((screen.width - rect.width) / 2).floored
        rect.height = (screen.height / 2).floored
        if action == .centerTop {
          rect.y = screen.y + screen.height - rect.height
        }
        return rect
      }
    case .upperLeft:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.height = (screen.height / 2).floored
        rect.y = screen.y + screen.height - rect.height
        return rect
      }
    case .upperRight:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.x = screen.x + screen.width - rect.width
        rect.height = (screen.height / 2).floored
        rect.y = screen.y + screen.height - rect.height
        return rect
      }
    case .lowerLeft:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.height = (screen.height / 2).floored
        return rect
      }
    case .lowerRight:
      return place(fraction) { fraction in
        var rect = screen
        rect.width = fraction.of(screen.width)
        rect.x = screen.x + screen.width - rect.width
        rect.height = (screen.height / 2).floored
        return rect
      }
    case .nextDisplay, .previousDisplay:
      // A window that fits keeps its size and is centered; a larger one fills the new screen.
      return window.fits(within: screen) ? centered(window, in: screen) : screen
    case .nextThird:
      return thirdsCycle(window, screen: screen, step: 1)
    case .previousThird:
      return thirdsCycle(window, screen: screen, step: -1)
    case .larger:
      return WindowResizer.resize(window, screen: screen, by: 30)
    case .smaller:
      return WindowResizer.resize(window, screen: screen, by: -30)
    case .leftSixty, .rightForty, .centerSeventy, .readingColumn, .custom1, .custom2, .custom3:
      // Handled above through `region(customRegions:)`.
      return CustomLayouts.frame(for: action.region(customRegions: customRegions) ?? Rect(x: 0, y: 0, width: 1, height: 1), in: screen)
    }
  }

  // MARK: - Center

  static func centered(_ window: Rect, in screen: Rect) -> Rect {
    var rect = window
    rect.x = ((screen.width - window.width) / 2).roundedHalfUp + screen.x
    rect.y = ((screen.height - window.height) / 2).roundedHalfUp + screen.y
    return rect
  }

  // MARK: - Halves and corners

  /// Builds the rect for `fraction` with `rectForFraction`. A seam for readability: each half and
  /// corner case above only says how to place a rect of a given size.
  static func place(_ fraction: Fraction, rectForFraction: (Fraction) -> Rect) -> Rect {
    rectForFraction(fraction)
  }

  // MARK: - Thirds

  /// The three vertical columns, left to right, then the three horizontal rows, top to bottom.
  static func thirds(of screen: Rect) -> [Rect] {
    let columnWidth = (screen.width / 3).floored
    let rowHeight = (screen.height / 3).floored
    let columns = (0..<3).map { i -> Rect in
      var third = screen
      third.x = screen.x + columnWidth * Double(i)
      third.width = columnWidth
      return third
    }
    let rows = (0..<3).map { i -> Rect in
      var third = screen
      third.y = screen.y + screen.height - rowHeight * Double(i + 1)
      third.height = rowHeight
      return third
    }
    return columns + rows
  }

  static func thirdsCycle(_ window: Rect, screen: Rect, step: Int) -> Rect {
    let candidates = thirds(of: screen)
    guard let index = candidates.firstIndex(where: { $0.isCentered(on: window) }) else {
      return candidates[0]
    }
    let count = candidates.count
    return candidates[((index + step) % count + count) % count]
  }
}
