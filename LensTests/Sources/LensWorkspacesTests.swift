import XCTest

@testable import Lens

final class LensWorkspacesTests: XCTestCase {
  private var directory: URL!
  private var fileURL: URL!

  override func setUpWithError() throws {
    try super.setUpWithError()
    directory = FileManager.default.temporaryDirectory.appendingPathComponent("LensWorkspacesTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    fileURL = directory.appendingPathComponent("Workspaces.json")
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: directory)
    try super.tearDownWithError()
  }

  func testNamesSurviveARelaunchAndClearingRemovesThem() {
    let workspaces = LensWorkspaces(fileURL: fileURL)
    workspaces.rename(slot: 1, to: "  Desk ")
    XCTAssertEqual(LensWorkspaces(fileURL: fileURL).name(slot: 1), "Desk")

    workspaces.clear(slot: 1)
    XCTAssertEqual(LensWorkspaces(fileURL: fileURL).name(slot: 1), "Workspace 2")
  }

  func testSlotsThatDoNotExistAreIgnored() {
    let workspaces = LensWorkspaces(fileURL: fileURL)

    workspaces.rename(slot: 9, to: "Nope")

    XCTAssertNil(workspaces.save(slot: 9))
    XCTAssertNil(workspaces.restore(slot: 9))
    XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
  }

  func testAnUnreadableFileIsKeptBeforeItIsReplaced() throws {
    let broken = Data("[{\"name\": \"Desk\",".utf8)
    try broken.write(to: fileURL)

    LensWorkspaces(fileURL: fileURL).rename(slot: 0, to: "New")

    let copy = directory.appendingPathComponent("Workspaces.unreadable.json")
    XCTAssertEqual(try Data(contentsOf: copy), broken)
    XCTAssertEqual(LensWorkspaces(fileURL: fileURL).name(slot: 0), "New")
  }
}
