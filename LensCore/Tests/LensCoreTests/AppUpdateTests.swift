import XCTest

@testable import LensCore

final class AppUpdateTests: XCTestCase {
  func testNewerNumbers() {
    XCTAssertTrue(AppUpdate.isNewer("0.4.0", than: "0.3.0"))
    XCTAssertTrue(AppUpdate.isNewer("0.10.0", than: "0.9.9"))
    XCTAssertTrue(AppUpdate.isNewer("1.0", than: "0.99.99"))
    XCTAssertTrue(AppUpdate.isNewer("v0.3.1", than: "0.3.0"))
    XCTAssertTrue(AppUpdate.isNewer("0.3.0.1", than: "0.3"))
  }

  func testSameOrOlderIsNotNewer() {
    XCTAssertFalse(AppUpdate.isNewer("0.3.0", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.3", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.2.9", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.3.0+5", than: "0.3.0"))
  }

  func testPrereleases() {
    XCTAssertTrue(AppUpdate.isNewer("0.4.0", than: "0.4.0-beta.3"))
    XCTAssertFalse(AppUpdate.isNewer("0.4.0-beta.3", than: "0.4.0"))
    XCTAssertTrue(AppUpdate.isNewer("0.4.0-beta.10", than: "0.4.0-beta.9"))
    XCTAssertTrue(AppUpdate.isNewer("0.4.0-beta.1", than: "0.3.0"))
    XCTAssertTrue(AppUpdate.isNewer("0.4.0-rc.1", than: "0.4.0-beta.2"))
    XCTAssertTrue(AppUpdate.isNewer("0.4.0-beta.1.1", than: "0.4.0-beta.1"))
  }

  func testGarbageIsNeverNewer() {
    XCTAssertFalse(AppUpdate.isNewer("", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("latest", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.4.x", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.4.0-", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0..4", than: "0.3.0"))
    XCTAssertFalse(AppUpdate.isNewer("0.4.0", than: ""))
  }

  func testOnlyThisRepositorysReleasesAreAllowed() {
    XCTAssertTrue(AppUpdate.isAllowedDownload("https://github.com/lecter255/Lens/releases/download/v0.4.0/Lens.zip"))
    XCTAssertFalse(AppUpdate.isAllowedDownload("http://github.com/lecter255/Lens/releases/download/v0.4.0/Lens.zip"))
    XCTAssertFalse(AppUpdate.isAllowedDownload("https://github.com/someone/Lens/releases/download/v0.4.0/Lens.zip"))
    XCTAssertFalse(AppUpdate.isAllowedDownload("https://github.com/lecter255/Lens/releases/download/../../x/Lens.zip"))
    XCTAssertFalse(AppUpdate.isAllowedDownload("https://github.com.evil.example/lecter255/Lens/releases/download/v1/Lens.zip"))
    XCTAssertTrue(AppUpdate.isAllowedReleasePage("https://github.com/lecter255/Lens/releases/tag/v0.4.0"))
    XCTAssertFalse(AppUpdate.isAllowedReleasePage("https://example.com/"))
  }
}
