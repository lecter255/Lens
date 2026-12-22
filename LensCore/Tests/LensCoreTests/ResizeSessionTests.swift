import XCTest

@testable import LensCore

final class ResizeSessionTests: XCTestCase {
  // Arbitrary opaque modifier masks, standing in for CGEventFlags.
  let option: UInt64 = 1 << 19
  let command: UInt64 = 1 << 20
  let control: UInt64 = 1 << 18
  var optionCommand: UInt64 { option | command }

  let screen = Rect(x: 0, y: 4, width: 1440, height: 873)

  func fractions(_ steps: [WindowAction], startingWith action: WindowAction) -> [String] {
    var tracker = ResizeSessionTracker()
    return ([action] + steps).map { "\(tracker.layout(for: $0, heldModifiers: optionCommand).fraction)" }
  }

  func testLeftHalfGrowsWithRightAndShrinksWithLeft() {
    XCTAssertEqual(
      fractions([.rightHalf, .rightHalf, .leftHalf, .leftHalf, .leftHalf], startingWith: .leftHalf),
      ["1/2", "2/3", "3/4", "2/3", "1/2", "1/3"])
  }

  func testRightHalfGrowsWithLeftAndShrinksWithRight() {
    XCTAssertEqual(
      fractions([.leftHalf, .rightHalf, .rightHalf, .rightHalf], startingWith: .rightHalf),
      ["1/2", "2/3", "1/2", "1/3", "1/4"])
  }

  func testTopAndBottomHalvesUseUpAndDown() {
    XCTAssertEqual(fractions([.bottomHalf, .topHalf, .topHalf], startingWith: .topHalf), ["1/2", "2/3", "1/2", "1/3"])
    XCTAssertEqual(fractions([.topHalf, .bottomHalf, .bottomHalf], startingWith: .bottomHalf), ["1/2", "2/3", "1/2", "1/3"])
  }

  func testCornersGrowAndShrinkTheirWidthWithTheOtherCornerOnTheSameRow() {
    XCTAssertEqual(fractions([.upperRight, .upperLeft, .upperLeft], startingWith: .upperLeft), ["1/2", "2/3", "1/2", "1/3"])
    XCTAssertEqual(fractions([.lowerLeft, .lowerRight], startingWith: .lowerRight), ["1/2", "2/3", "1/2"])
  }

  func testSizesStopAtEitherEndWithoutWrapping() {
    XCTAssertEqual(
      fractions([.rightHalf, .rightHalf, .rightHalf, .rightHalf], startingWith: .leftHalf),
      ["1/2", "2/3", "3/4", "3/4", "3/4"])
    XCTAssertEqual(
      fractions([.leftHalf, .leftHalf, .leftHalf, .leftHalf], startingWith: .leftHalf),
      ["1/2", "1/3", "1/4", "1/4", "1/4"])
  }

  func testTheSessionKeepsItsAnchorWhenGrowing() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .leftHalf, heldModifiers: optionCommand)
    let grown = tracker.layout(for: .rightHalf, heldModifiers: optionCommand)
    XCTAssertEqual(grown.action, .leftHalf, "growing a left half lays out a wider left half, not a right half")
    let frame = WindowLayout.frame(for: grown.action, window: screen, sourceScreen: screen, destinationScreen: screen, fraction: grown.fraction)
    XCTAssertEqual(frame, Rect(x: 0, y: 4, width: 960, height: 873))
  }

  func testReleasingAModifierEndsTheSessionAndTheNextPressStartsAtOneHalf() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .leftHalf, heldModifiers: optionCommand)
    _ = tracker.layout(for: .rightHalf, heldModifiers: optionCommand)
    tracker.modifiersChanged(command)  // let go of option
    XCTAssertNil(tracker.session)
    let next = tracker.layout(for: .rightHalf, heldModifiers: optionCommand)
    XCTAssertEqual(next, ResizeSessionTracker.Layout(action: .rightHalf, fraction: .oneHalf))
    XCTAssertEqual(tracker.session?.action, .rightHalf)
  }

  func testAPressWithFewerModifiersThanTheSessionStartsANewSession() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .upperLeft, heldModifiers: control | command)
    let next = tracker.layout(for: .upperRight, heldModifiers: command)
    XCTAssertEqual(next, ResizeSessionTracker.Layout(action: .upperRight, fraction: .oneHalf))
  }

  func testExtraModifiersDoNotEndTheSession() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .leftHalf, heldModifiers: optionCommand)
    tracker.modifiersChanged(optionCommand | control)
    XCTAssertEqual(tracker.layout(for: .rightHalf, heldModifiers: optionCommand | control).fraction, Fraction(numerator: 2, denominator: 3))
  }

  func testAnActionOutsideTheSessionStartsOverWithThatAction() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .leftHalf, heldModifiers: optionCommand)
    _ = tracker.layout(for: .rightHalf, heldModifiers: optionCommand)
    // Up arrow during a left-half session: a fresh top half.
    XCTAssertEqual(tracker.layout(for: .topHalf, heldModifiers: optionCommand), ResizeSessionTracker.Layout(action: .topHalf, fraction: .oneHalf))
    XCTAssertEqual(tracker.session?.action, .topHalf)
    // Fullscreen ends the session altogether.
    XCTAssertEqual(tracker.layout(for: .fullscreen, heldModifiers: optionCommand).action, .fullscreen)
    XCTAssertNil(tracker.session)
  }

  func testAPressWithNoModifiersHeldDoesNotStartASession() {
    var tracker = ResizeSessionTracker()
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: 0).fraction, .oneHalf)
    XCTAssertNil(tracker.session)
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: 0).fraction, .oneHalf)
  }

  func testOnlyHalvesCornersAndCenterBandsStartSessions() {
    for action in WindowAction.allCases {
      let expected: Set<WindowAction> = [
        .leftHalf, .rightHalf, .topHalf, .bottomHalf, .upperLeft, .upperRight, .lowerLeft, .lowerRight,
        .centerTop, .centerBottom,
      ]
      XCTAssertEqual(ResizeSession(action: action) != nil, expected.contains(action), "\(action)")
    }
  }
}

final class CenterBandSessionTests: XCTestCase {
  let held: UInt64 = (1 << 18) | (1 << 19) | (1 << 20)
  let screen = Rect(x: 0, y: 4, width: 1440, height: 873)

  func layouts(_ presses: [WindowAction], centerWidth: Fraction = .oneHalf) -> [String] {
    var tracker = ResizeSessionTracker()
    tracker.centerWidth = centerWidth
    return presses.map {
      let layout = tracker.layout(for: $0, heldModifiers: held)
      return "\(layout.action == .centerTop ? "top" : layout.action == .centerBottom ? "bottom" : "\(layout.action)") \(layout.fraction)"
    }
  }

  func testDisplayShortcutsWidenAndNarrowAroundTheCenter() {
    XCTAssertEqual(
      layouts([.centerTop, .nextDisplay, .nextDisplay, .nextDisplay, .nextDisplay, .previousDisplay]),
      ["top 1/2", "top 2/3", "top 3/4", "top 1/1", "top 1/1", "top 3/4"])
    XCTAssertEqual(
      layouts([.centerBottom, .previousDisplay, .previousDisplay, .previousDisplay]),
      ["bottom 1/2", "bottom 1/3", "bottom 1/4", "bottom 1/4"])
  }

  func testUpAndDownSwitchBetweenTopAndBottomAtTheSameWidth() {
    XCTAssertEqual(
      layouts([.centerTop, .nextDisplay, .centerBottom, .nextDisplay, .centerTop]),
      ["top 1/2", "top 2/3", "bottom 2/3", "bottom 3/4", "top 3/4"])
  }

  func testStartsAtTheChosenWidth() {
    XCTAssertEqual(
      layouts([.centerTop, .previousDisplay], centerWidth: Fraction(numerator: 2, denominator: 3)),
      ["top 2/3", "top 1/2"])
    XCTAssertEqual(layouts([.centerTop], centerWidth: Fraction(numerator: 1, denominator: 4)), ["top 1/4"])
    XCTAssertEqual(layouts([.centerTop], centerWidth: Fraction(numerator: 1, denominator: 5)), ["top 1/2"])
  }

  func testAPressWithNoModifiersUsesTheStartingWidth() {
    var tracker = ResizeSessionTracker()
    tracker.centerWidth = Fraction(numerator: 1, denominator: 3)
    XCTAssertEqual(tracker.layout(for: .centerBottom, heldModifiers: 0).fraction, Fraction(numerator: 1, denominator: 3))
    XCTAssertNil(tracker.session)
  }

  func testDisplayShortcutsStillMoveDisplaysOutsideACenterBandSession() {
    var tracker = ResizeSessionTracker()
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: held).action, .leftHalf)
    XCTAssertEqual(tracker.layout(for: .nextDisplay, heldModifiers: held).action, .nextDisplay)
    XCTAssertNil(tracker.session)
    _ = tracker.layout(for: .centerTop, heldModifiers: held)
    tracker.modifiersChanged(0)
    XCTAssertEqual(tracker.layout(for: .nextDisplay, heldModifiers: held).action, .nextDisplay)
  }

  func testArrowKeysResizeAndSwitchWhicheverShortcutTheyBelongTo() {
    var tracker = ResizeSessionTracker()
    func press(_ action: WindowAction, _ arrow: ArrowKey?) -> String {
      let layout = tracker.layout(for: action, heldModifiers: held, arrow: arrow)
      return "\(layout.action == .centerTop ? "top" : layout.action == .centerBottom ? "bottom" : "\(layout.action)") \(layout.fraction)"
    }
    // Ctrl+Cmd+arrows: Center Top and Bottom on ↑ ↓, the top corners on ← →.
    XCTAssertEqual(press(.centerTop, .up), "top 1/2")
    XCTAssertEqual(press(.upperRight, .right), "top 2/3")
    XCTAssertEqual(press(.upperRight, .right), "top 3/4")
    XCTAssertEqual(press(.upperLeft, .left), "top 2/3")
    XCTAssertEqual(press(.centerBottom, .down), "bottom 2/3")
    XCTAssertEqual(press(.centerTop, .up), "top 2/3")
    // After letting go, the corner shortcuts are corners again.
    tracker.modifiersChanged(0)
    XCTAssertEqual(press(.upperLeft, .left), "upperLeft 1/2")
  }

  func testArrowKeysDoNotChangeHalfSessions() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .leftHalf, heldModifiers: held, arrow: .left)
    XCTAssertEqual(tracker.layout(for: .rightHalf, heldModifiers: held, arrow: .right).fraction, Fraction(numerator: 2, denominator: 3))
    XCTAssertEqual(tracker.layout(for: .upperLeft, heldModifiers: held, arrow: .left).action, .upperLeft)
  }

  func testArrowKeyCodes() {
    XCTAssertEqual(ArrowKey(keyCode: 123), .left)
    XCTAssertEqual(ArrowKey(keyCode: 126), .up)
    XCTAssertNil(ArrowKey(keyCode: 0))
    for arrow in [ArrowKey.left, .right, .up, .down] {
      XCTAssertEqual(ArrowKey(keyCode: arrow.keyCode), arrow)
    }
  }

  func testHalfShortcutsEndACenterBandSession() {
    var tracker = ResizeSessionTracker()
    _ = tracker.layout(for: .centerTop, heldModifiers: held)
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: held).action, .leftHalf)
    XCTAssertEqual(tracker.session?.action, .leftHalf)
  }

  func testFramesAreCenteredHalvesOfTheScreen() {
    func frame(_ action: WindowAction, _ fraction: Fraction) -> Rect {
      WindowLayout.frame(for: action, window: screen, sourceScreen: screen, destinationScreen: screen, fraction: fraction)
    }
    XCTAssertEqual(frame(.centerTop, .oneHalf), Rect(x: 360, y: 4 + 873 - 436, width: 720, height: 436))
    XCTAssertEqual(frame(.centerBottom, .oneHalf), Rect(x: 360, y: 4, width: 720, height: 436))
    XCTAssertEqual(frame(.centerTop, Fraction(numerator: 2, denominator: 3)), Rect(x: 240, y: 441, width: 960, height: 436))
    XCTAssertEqual(frame(.centerTop, Fraction(numerator: 1, denominator: 4)), Rect(x: 540, y: 441, width: 360, height: 436))
    XCTAssertEqual(frame(.centerBottom, CenterBand.full), Rect(x: 0, y: 4, width: 1440, height: 436))
  }

  func testFramesKeepTheWindowGap() {
    let frame = WindowLayout.frame(
      for: .centerTop, window: screen, sourceScreen: screen, destinationScreen: screen, fraction: .oneHalf, gap: 10)
    XCTAssertEqual(screen.maxY - frame.maxY, 10)
    XCTAssertEqual(frame.minX - screen.minX, screen.maxX - frame.maxX, accuracy: 1)
  }
}

final class CenterBandStartWidthTests: XCTestCase {
  func testDefaultsToTheLastWidthUsedStartingAtOneHalf() {
    XCTAssertEqual(CenterBandStartWidth(storedValue: nil), .lastUsed)
    XCTAssertEqual(CenterBandStartWidth(storedValue: "bogus"), .lastUsed)
    XCTAssertEqual(CenterBandStartWidth.lastUsed.width(lastUsed: nil), .oneHalf)
    XCTAssertEqual(CenterBandStartWidth.lastUsed.width(lastUsed: "3/4"), Fraction(numerator: 3, denominator: 4))
    XCTAssertEqual(CenterBandStartWidth.lastUsed.width(lastUsed: "1/1"), CenterBand.full)
    XCTAssertEqual(CenterBandStartWidth.lastUsed.width(lastUsed: "1/4"), Fraction(numerator: 1, denominator: 4))
    XCTAssertEqual(CenterBandStartWidth.lastUsed.width(lastUsed: "1/5"), .oneHalf)
  }

  func testFixedChoicesIgnoreTheLastWidth() {
    XCTAssertEqual(CenterBandStartWidth(storedValue: "2/3").width(lastUsed: "1/3"), Fraction(numerator: 2, denominator: 3))
    XCTAssertEqual(CenterBandStartWidth.oneThird.width(lastUsed: nil), Fraction(numerator: 1, denominator: 3))
    XCTAssertEqual(CenterBandStartWidth.oneHalf.width(lastUsed: "3/4"), .oneHalf)
  }
}

final class ResizeSizePreferenceTests: XCTestCase {
  let quarter = Fraction(numerator: 1, denominator: 4)
  let third = Fraction(numerator: 1, denominator: 3)
  let twoThirds = Fraction(numerator: 2, denominator: 3)
  let threeQuarters = Fraction(numerator: 3, denominator: 4)

  func testNothingStoredMeansEverySize() {
    XCTAssertEqual(ResizeSizePreference.sizes(fromStored: nil), ResizeSession.sizes)
  }

  func testStoredSizesAlwaysKeepAHalfAndIgnoreJunk() {
    XCTAssertEqual(
      ResizeSizePreference.sizes(fromStored: ["3/4", "bogus", "1/3"]), [third, .oneHalf, threeQuarters])
    XCTAssertEqual(ResizeSizePreference.sizes(fromStored: []), [.oneHalf])
  }

  func testStoredValueRoundTrips() {
    let stored = ResizeSizePreference.storedValue(for: [threeQuarters, quarter])
    XCTAssertEqual(stored, ["1/4", "1/2", "3/4"])
    XCTAssertEqual(ResizeSizePreference.sizes(fromStored: stored), [quarter, .oneHalf, threeQuarters])
  }

  func testSessionStepsOnlyThroughChosenSizes() {
    var tracker = ResizeSessionTracker()
    tracker.sizes = [.oneHalf, twoThirds]
    let held: UInt64 = 1 << 20
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: held).fraction, .oneHalf)
    // Shrinking stops at 1/2, the smallest chosen size.
    XCTAssertEqual(tracker.layout(for: .leftHalf, heldModifiers: held).fraction, .oneHalf)
    XCTAssertEqual(tracker.layout(for: .rightHalf, heldModifiers: held).fraction, twoThirds)
    XCTAssertEqual(tracker.layout(for: .rightHalf, heldModifiers: held).fraction, twoThirds)
  }

  func testFeedbackUsesChosenSizes() {
    let feedback = SnapFeedback.make(
      action: .leftHalf, fraction: .oneHalf, sessionActive: true,
      window: Rect(x: 0, y: 0, width: 500, height: 800), screen: Rect(x: 0, y: 0, width: 1000, height: 800),
      sizes: [.oneHalf, twoThirds])
    XCTAssertEqual(feedback.steps, ["½", "⅔"])
    XCTAssertEqual(feedback.currentStep, 0)
    XCTAssertEqual(feedback.hint, "Opposite for ⅔")
  }
}
