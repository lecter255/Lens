import XCTest

@testable import Lens

final class LensUpdaterTests: XCTestCase {
  private var suiteName: String!
  private var defaults: UserDefaults!
  /// The checks that were started and haven't been answered yet, oldest first.
  private var pendingFetches: [(LensUpdater.Release?) -> Void] = []
  private var updater: LensUpdater!

  private let newer = LensUpdaterTests.release("9999.0.0")

  override func setUpWithError() throws {
    try super.setUpWithError()
    suiteName = "LensUpdaterTests-\(UUID().uuidString)"
    defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    pendingFetches = []
    updater = LensUpdater(defaults: defaults) { [unowned self] completion in
      self.pendingFetches.append(completion)
    }
  }

  override func tearDownWithError() throws {
    updater = nil
    defaults.removePersistentDomain(forName: suiteName)
    try super.tearDownWithError()
  }

  func testOpeningThePanelSendsNothingUntilThePersonSaysYes() {
    updater.checkInBackgroundIfAllowed()
    XCTAssertTrue(pendingFetches.isEmpty)

    updater.answerCheckQuestion(false)
    updater.checkInBackgroundIfAllowed()
    XCTAssertTrue(pendingFetches.isEmpty)
  }

  func testEachOpeningChecksAndOffersANewerVersion() {
    updater.checksAutomatically = true

    updater.checkInBackgroundIfAllowed()
    XCTAssertEqual(updater.state, .idle)
    answerFetch(Self.release("0.0.1"))
    XCTAssertEqual(updater.state, .idle)

    updater.checkInBackgroundIfAllowed()
    answerFetch(newer)
    XCTAssertEqual(updater.state, .available(newer))
  }

  func testOpeningThePanelAgainDuringACheckDoesNotStartASecondOne() {
    updater.checksAutomatically = true

    updater.checkInBackgroundIfAllowed()
    updater.checkInBackgroundIfAllowed()

    XCTAssertEqual(pendingFetches.count, 1)
  }

  func testAnOfferStaysUpWhileCheckingAgainAndWhenTheCheckFails() {
    updater.checksAutomatically = true
    updater.checkInBackgroundIfAllowed()
    answerFetch(newer)

    updater.checkInBackgroundIfAllowed()
    XCTAssertEqual(updater.state, .available(newer))
    answerFetch(nil)
    XCTAssertEqual(updater.state, .available(newer))
    XCTAssertEqual(updater.lastCheck, .never)

    let newest = Self.release("9999.0.1")
    updater.checkInBackgroundIfAllowed()
    answerFetch(newest)
    XCTAssertEqual(updater.state, .available(newest))
  }

  func testTurningChecksOffDropsACheckThatIsStillRunning() {
    updater.checksAutomatically = true
    updater.checkInBackgroundIfAllowed()

    updater.checksAutomatically = false
    answerFetch(newer)

    XCTAssertEqual(updater.state, .idle)
  }

  func testAFailureMessageIsNotReplaced() {
    updater.checksAutomatically = true
    updater.checkInBackgroundIfAllowed()
    // Refused before any download starts, because the link isn't one of Lens's releases.
    var elsewhere = newer
    elsewhere.url = "https://example.com/Lens.zip"
    updater.install(elsewhere)
    let failure = updater.state
    guard case .failed = failure else {
      return XCTFail("Expected the update to fail, got \(failure)")
    }

    answerFetch(newer)
    XCTAssertEqual(updater.state, failure)

    updater.checkInBackgroundIfAllowed()
    XCTAssertTrue(pendingFetches.isEmpty)
  }

  private func answerFetch(_ release: LensUpdater.Release?) {
    pendingFetches.removeFirst()(release)
  }

  private static func release(_ version: String) -> LensUpdater.Release {
    LensUpdater.Release(
      version: version,
      url: "https://github.com/lecter255/Lens/releases/download/v\(version)/Lens.zip",
      sha256: String(repeating: "0", count: 64),
      notes: nil)
  }
}
