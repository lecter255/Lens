import XCTest

@testable import SpectacleCore

final class CustomLayoutsTests: XCTestCase {
  let screen = Rect(x: 0, y: 4, width: 1440, height: 873)
  let anyWindow = Rect(x: 100, y: 100, width: 400, height: 300)

  private func frame(_ action: WindowAction, gap: Double = 0, customRegions: [Rect] = CustomLayouts.defaultRegions) -> Rect {
    WindowLayout.frame(
      for: action, window: anyWindow, sourceScreen: screen, destinationScreen: screen, gap: gap,
      customRegions: customRegions)
  }

  func testFixedSizes() {
    XCTAssertEqual(frame(.leftSixty), Rect(x: 0, y: 4, width: 864, height: 873))
    XCTAssertEqual(frame(.rightForty), Rect(x: 864, y: 4, width: 576, height: 873))
    XCTAssertEqual(frame(.readingColumn), Rect(x: 360, y: 4, width: 720, height: 873))
    // 70% wide and 80% tall, centered: top edge 10% down (87), bottom edge 90% down (785).
    XCTAssertEqual(frame(.centerSeventy), Rect(x: 216, y: 4 + 873 - 785, width: 1008, height: 785 - 87))
  }

  func testLeftSixtyAndRightFortyMeetOnOddWidths() {
    for width in [1081.0, 1439, 2561, 999] {
      let screen = Rect(x: -width, y: 0, width: width, height: 900)
      let left = WindowLayout.frame(for: .leftSixty, window: anyWindow, sourceScreen: screen, destinationScreen: screen)
      let right = WindowLayout.frame(for: .rightForty, window: anyWindow, sourceScreen: screen, destinationScreen: screen)
      XCTAssertEqual(left.maxX, right.minX, "width \(width)")
      XCTAssertEqual(left.minX, screen.minX)
      XCTAssertEqual(right.maxX, screen.maxX)
    }
  }

  func testCustomLayoutsUseTheirRegions() {
    let regions = [
      Rect(x: 0.5, y: 0, width: 0.5, height: 0.5),
      Rect(x: 0, y: 0, width: 1, height: 1),
      Rect(x: 0.25, y: 0.25, width: 0.5, height: 0.5),
    ]
    XCTAssertEqual(frame(.custom1, customRegions: regions), Rect(x: 720, y: 4 + 873 - 436, width: 720, height: 436))
    XCTAssertEqual(frame(.custom2, customRegions: regions), screen)
    XCTAssertEqual(frame(.custom3, customRegions: CustomLayouts.defaultRegions), Rect(x: 144, y: 4 + 873 - 785, width: 1152, height: 785 - 87))
  }

  func testStoredRegionsRoundTripAndFallBack() {
    let stored = CustomLayouts.storedValue(of: [
      Rect(x: 0, y: 0, width: 0.6, height: 1),
      Rect(x: 0.1, y: 0.2, width: 0.3, height: 0.4),
      Rect(x: 0, y: 0, width: 1, height: 1),
    ])
    XCTAssertEqual(stored, ["0,0,60,100", "10,20,30,40", "0,0,100,100"])
    let regions = CustomLayouts.regions(fromStored: stored)
    XCTAssertEqual(regions[0], Rect(x: 0, y: 0, width: 0.6, height: 1))
    XCTAssertEqual(CustomLayouts.storedValue(of: regions), stored)

    let broken = CustomLayouts.regions(fromStored: ["nonsense", "1,2,3"])
    XCTAssertEqual(broken, CustomLayouts.defaultRegions)
    XCTAssertEqual(CustomLayouts.regions(fromStored: nil), CustomLayouts.defaultRegions)
  }

  func testStoredRegionsAreClampedOntoTheScreen() {
    XCTAssertEqual(CustomLayouts.region(fromStored: "80,0,50,100"), Rect(x: 0.5, y: 0, width: 0.5, height: 1))
    XCTAssertEqual(CustomLayouts.region(fromStored: "-10,0,0,200"), Rect(x: 0, y: 0, width: 0.05, height: 1))
  }

  func testEveryRegionLayoutStaysOnScreenWithWholePixels() {
    let screens = [screen, Rect(x: -1920, y: 0, width: 1920, height: 1055), Rect(x: 0, y: 0, width: 1081, height: 1897)]
    for screen in screens {
      for action in WindowAction.allCases where action.fixedRegion != nil || action.customIndex != nil {
        for gap in [0.0, 8, 13] {
          let window = WindowLayout.frame(
            for: action, window: anyWindow, sourceScreen: screen, destinationScreen: screen, gap: gap)
          XCTAssertTrue(screen.contains(window), "\(action) gap \(gap) on \(screen): \(window)")
          for value in [window.x, window.y, window.width, window.height] {
            XCTAssertEqual(value, value.rounded(), "\(action) gave \(window)")
          }
        }
      }
    }
  }

  func testEveryNewActionHasNamesAndAnIcon() {
    for action in WindowAction.allCases where action.fixedRegion != nil || action.customIndex != nil {
      XCTAssertFalse(action.title.isEmpty)
      XCTAssertFalse(action.shortTitle.isEmpty)
      XCTAssertNotNil(action.iconRegion, "\(action)")
      XCTAssertNil(action.resizeMirror)
      XCTAssertTrue(action.usesWindowGap)
    }
  }
}

final class WindowGapTests: XCTestCase {
  let screen = Rect(x: 0, y: 4, width: 1440, height: 873)
  let anyWindow = Rect(x: 100, y: 100, width: 400, height: 300)

  private func frame(_ action: WindowAction, gap: Double, fraction: Fraction = .oneHalf) -> Rect {
    WindowLayout.frame(
      for: action, window: anyWindow, sourceScreen: screen, destinationScreen: screen, fraction: fraction, gap: gap)
  }

  func testNoGapChangesNothing() {
    for action in WindowAction.allCases {
      XCTAssertEqual(
        frame(action, gap: 0),
        WindowLayout.frame(for: action, window: anyWindow, sourceScreen: screen, destinationScreen: screen),
        "\(action)")
    }
  }

  func testHalvesKeepAWholeGapFromTheEdgesAndEachOther() {
    let left = frame(.leftHalf, gap: 10)
    let right = frame(.rightHalf, gap: 10)
    XCTAssertEqual(left.minX - screen.minX, 10)
    XCTAssertEqual(left.minY - screen.minY, 10)
    XCTAssertEqual(screen.maxY - left.maxY, 10)
    XCTAssertEqual(screen.maxX - right.maxX, 10)
    XCTAssertEqual(right.minX - left.maxX, 10)
  }

  func testCornersKeepAGapBetweenRows() {
    let upper = frame(.upperLeft, gap: 8)
    let lower = frame(.lowerLeft, gap: 8)
    // An odd screen height leaves one spare pixel between the rows, with or without a gap.
    XCTAssertTrue((8...9).contains(upper.minY - lower.maxY), "\(upper) \(lower)")
    XCTAssertEqual(screen.maxY - upper.maxY, 8)
    XCTAssertEqual(lower.minY - screen.minY, 8)
  }

  func testFillScreenIsInsetByTheGap() {
    XCTAssertEqual(frame(.fullscreen, gap: 12), screen.insetBy(12))
  }

  func testCenterDisplaysAndResizingIgnoreTheGap() {
    for action in [WindowAction.center, .larger, .smaller, .nextDisplay, .previousDisplay] {
      XCTAssertEqual(
        frame(action, gap: 16),
        WindowLayout.frame(for: action, window: anyWindow, sourceScreen: screen, destinationScreen: screen),
        "\(action)")
    }
  }

  func testThirdsStillCycleWithAGap() {
    var window = anyWindow
    var seen: [Rect] = []
    for _ in 0..<6 {
      window = WindowLayout.frame(
        for: .nextThird, window: window, sourceScreen: screen, destinationScreen: screen, gap: 10)
      seen.append(window)
    }
    XCTAssertEqual(Set(seen).count, 6, "\(seen)")
    let again = WindowLayout.frame(
      for: .nextThird, window: window, sourceScreen: screen, destinationScreen: screen, gap: 10)
    XCTAssertEqual(again, seen[0])
  }

  func testLayoutMatchRecognisesLayoutsWithAGap() {
    for action in WindowAction.allCases where action.resizeMirror != nil {
      for fraction in ResizeSession.sizes {
        let window = frame(action, gap: 10, fraction: fraction)
        XCTAssertEqual(
          LayoutMatch.match(window: window, screen: screen, gap: 10),
          LayoutMatch(action: action, fraction: fraction), "\(action) at \(fraction)")
      }
    }
    XCTAssertEqual(
      LayoutMatch.match(window: frame(.readingColumn, gap: 10), screen: screen, gap: 10)?.action, .readingColumn)
    XCTAssertEqual(LayoutMatch.match(window: frame(.fullscreen, gap: 10), screen: screen, gap: 10)?.action, .fullscreen)
  }

  func testGapIsClamped() {
    XCTAssertEqual(WindowGap.clamped(-4), 0)
    XCTAssertEqual(WindowGap.clamped(7.6), 8)
    XCTAssertEqual(WindowGap.clamped(100), 24)
  }
}
