import XCTest

@testable import SpectacleCore

final class WorkspaceTests: XCTestCase {
  private func saved(_ title: String, display: String = "A", region: Rect = Rect(x: 0, y: 0, width: 0.5, height: 1)) -> SavedWindow {
    SavedWindow(bundleID: "com.example", appName: "Example", title: title, displayID: display, region: region)
  }

  func testTitlesMatchFirstThenOrder() {
    let pairs = WorkspaceLayout.assign(saved: [saved("Notes"), saved("Inbox"), saved("Draft")], openTitles: ["Inbox", "Other", "Notes"])
    XCTAssertEqual(pairs.map { $0.saved }, [0, 1, 2])
    XCTAssertEqual(pairs.map { $0.open }, [2, 0, 1])
  }

  func testMoreSavedThanOpenLeavesTheRest() {
    let pairs = WorkspaceLayout.assign(saved: [saved("A"), saved("B"), saved("C")], openTitles: ["X"])
    XCTAssertEqual(pairs.count, 1)
    XCTAssertEqual(pairs[0].saved, 0)
    XCTAssertEqual(pairs[0].open, 0)
  }

  func testEmptyTitlesPairInOrder() {
    let pairs = WorkspaceLayout.assign(saved: [saved(""), saved("")], openTitles: ["", ""])
    XCTAssertEqual(pairs.map { $0.open }, [0, 1])
  }

  func testWindowsGoBackToTheirDisplayOrTheFallback() {
    let left = WorkspaceDisplay(id: "A", visibleFrame: Rect(x: 0, y: 0, width: 1000, height: 800))
    let right = WorkspaceDisplay(id: "B", visibleFrame: Rect(x: 1000, y: 0, width: 2000, height: 1000))
    let window = saved("x", display: "B", region: Rect(x: 0.5, y: 0, width: 0.5, height: 1))
    XCTAssertEqual(
      WorkspaceLayout.frame(for: window, displays: [left, right], fallback: left),
      Rect(x: 2000, y: 0, width: 1000, height: 1000))
    XCTAssertEqual(
      WorkspaceLayout.frame(for: window, displays: [left], fallback: left),
      Rect(x: 500, y: 0, width: 500, height: 800))
  }

  func testRegionRoundTripsThroughAFrame() {
    let screen = Rect(x: -1920, y: 0, width: 1920, height: 1055)
    let window = Rect(x: -1920, y: 0, width: 960, height: 1055)
    let region = WorkspaceLayout.region(of: window, in: screen)
    XCTAssertEqual(region, Rect(x: 0, y: 0, width: 0.5, height: 1))
    XCTAssertEqual(CustomLayouts.frame(for: region, in: screen), window)
  }

  func testSummaryAndAppNames() {
    var workspace = Workspace(name: "Desk", windows: [])
    XCTAssertEqual(workspace.summary, "Empty")
    workspace.windows = [saved("a"), saved("b", display: "B")]
    XCTAssertEqual(workspace.summary, "2 windows · 2 displays")
    workspace.windows = [saved("a")]
    XCTAssertEqual(workspace.summary, "1 window")
    XCTAssertEqual(workspace.appNames, ["Example"])
  }
}
