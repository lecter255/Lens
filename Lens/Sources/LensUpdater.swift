import AppKit
import CryptoKit
import Security

/// Tells people when a newer Lens is out and installs it in one click.
///
/// Privacy: nothing is fetched until the person has said yes, either to the one-time question in the
/// menu bar panel or by turning on "Check for updates automatically" in Settings. With it on,
/// Lens fetches one small file (`latest.json`) from GitHub Releases each time it starts and each time
/// the panel opens. "Check for Updates" in Settings fetches it once on request.
///
/// Updating downloads Lens.zip from the same release, checks its SHA-256 against `latest.json`,
/// checks that the new app has the same bundle identifier and satisfies the running app's own
/// designated requirement (same bundle ID, signed by the same certificate), swaps the app in place
/// and relaunches it. Because the signing identity doesn't change, macOS keeps the Accessibility
/// permission. Files that Lens downloads itself aren't quarantined, and the flag is cleared anyway,
/// as the install script does, so Gatekeeper doesn't stop the new copy from opening.
final class LensUpdater {
  static let shared = LensUpdater()

  /// Posted on the main queue whenever `state` or `lastCheck` changes.
  static let changedNotification = Notification.Name("LensUpdaterChangedNotification")

  /// The one-line install command, offered when the in-app update can't finish.
  static let installCommand = "curl -fsSL https://github.com/lecter255/Lens/releases/latest/download/install.sh | bash"

  /// "LensCheckForUpdates" in user defaults: missing until the person answers, then true or false.
  private static let checkPreferenceKey = "LensCheckForUpdates"

  struct Release: Decodable, Equatable {
    var version: String
    var url: String
    var sha256: String
    var notes: String?
  }

  enum State: Equatable {
    case idle
    case checking
    case available(Release)
    case updating(Release)
    case failed(String)
  }

  enum LastCheck: Equatable {
    case never
    case upToDate
    case failed
  }

  private(set) var state: State = .idle {
    didSet { if state != oldValue { notify() } }
  }

  /// The result of the last check, for the line under "Check for Updates" in Settings.
  private(set) var lastCheck: LastCheck = .never {
    didSet { if lastCheck != oldValue { notify() } }
  }

  /// The newer release found by the last successful check.
  private var offeredRelease: Release?

  /// Whether the person has been asked about update checks yet.
  var hasAnsweredCheckQuestion: Bool {
    defaults.object(forKey: Self.checkPreferenceKey) != nil
  }

  /// Whether Lens checks for updates each time it starts and each time the panel opens.
  var checksAutomatically: Bool {
    get { defaults.bool(forKey: Self.checkPreferenceKey) }
    set {
      defaults.set(newValue, forKey: Self.checkPreferenceKey)
      notify()
    }
  }

  var currentVersion: String {
    LensUtilities.applicationVersion
  }

  /// The release on offer, if there is one.
  var availableRelease: Release? {
    if case .available(let release) = state {
      return release
    }
    return nil
  }

  /// Fetches `latest.json` and calls back on the main queue, with nil when that didn't work.
  typealias FetchLatestRelease = (@escaping (Release?) -> Void) -> Void

  private let defaults: UserDefaults
  private let fetchLatestRelease: FetchLatestRelease
  /// Whether a check started by opening the panel is still running.
  private var isCheckingInBackground = false

  /// Tests pass their own defaults and fetch; the app uses `shared`.
  init(defaults: UserDefaults = .standard, fetchLatestRelease: @escaping FetchLatestRelease = LensUpdater.download) {
    self.defaults = defaults
    self.fetchLatestRelease = fetchLatestRelease
  }

  private static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    configuration.timeoutIntervalForRequest = 20
    configuration.timeoutIntervalForResource = 300
    configuration.httpAdditionalHeaders = ["User-Agent": "Lens"]
    return URLSession(configuration: configuration)
  }()

  // MARK: - Checking

  /// Called once at launch. Checks only if the person has turned checks on.
  func checkAtStartupIfAllowed() {
    if checksAutomatically {
      check()
    }
  }

  /// Called each time the panel opens. Checks only if the person has turned checks on, and doesn't
  /// touch what the panel shows while it runs, so a banner that is already there doesn't flicker. A
  /// check that fails, say with no network, changes nothing.
  func checkInBackgroundIfAllowed() {
    guard checksAutomatically, !isCheckingInBackground, canApplyBackgroundCheck else {
      return
    }
    isCheckingInBackground = true
    fetchLatestRelease { [weak self] release in
      guard let self = self else {
        return
      }
      self.isCheckingInBackground = false
      // The person may have clicked Update, or turned checks off, while this was running.
      if let release = release, self.checksAutomatically, self.canApplyBackgroundCheck {
        self.finishCheck(release)
      }
    }
  }

  /// False while another check or an update runs, and while a failure message waits to be read.
  private var canApplyBackgroundCheck: Bool {
    switch state {
    case .idle, .available: return true
    case .checking, .updating, .failed: return false
    }
  }

  /// The answer to the one-time question in the panel.
  func answerCheckQuestion(_ allow: Bool) {
    checksAutomatically = allow
    if allow {
      check()
    }
  }

  /// Fetches `latest.json` and offers the release in it if it is newer than this copy.
  func check() {
    switch state {
    case .checking, .updating:
      return
    default:
      break
    }
    state = .checking
    fetchLatestRelease { [weak self] release in
      self?.finishCheck(release)
    }
  }

  static func download(completion: @escaping (Release?) -> Void) {
    guard let url = URL(string: AppUpdate.latestReleaseInfoURL) else {
      completion(nil)
      return
    }
    session.dataTask(with: url) { data, response, error in
      let release = LensUpdater.decodeRelease(data: data, response: response, error: error)
      DispatchQueue.main.async {
        completion(release)
      }
    }.resume()
  }

  private static func decodeRelease(data: Data?, response: URLResponse?, error: Error?) -> Release? {
    guard error == nil, let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
      let release = try? JSONDecoder().decode(Release.self, from: data),
      AppUpdate.isAllowedDownload(release.url),
      release.sha256.count == 64
    else {
      return nil
    }
    return release
  }

  private func finishCheck(_ release: Release?) {
    guard let release = release else {
      lastCheck = .failed
      state = offeredRelease.map { .available($0) } ?? .idle
      return
    }
    if AppUpdate.isNewer(release.version, than: currentVersion) {
      lastCheck = .never
      offeredRelease = release
      state = .available(release)
    } else {
      lastCheck = .upToDate
      offeredRelease = nil
      state = .idle
    }
  }

  /// Opens the release's page on GitHub.
  func showReleaseNotes(_ release: Release) {
    let page = release.notes.flatMap { AppUpdate.isAllowedReleasePage($0) ? $0 : nil }
      ?? AppUpdate.releasePagePrefix + "tag/v" + release.version
    if let url = URL(string: page) {
      NSWorkspace.shared.open(url)
    }
  }

  /// Hides a failure message and goes back to offering the release, if there was one.
  func dismissFailure() {
    if case .failed = state {
      state = offeredRelease.map { .available($0) } ?? .idle
    }
  }

  /// Copies the install command, for when the in-app update can't finish.
  func copyInstallCommand() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(Self.installCommand, forType: .string)
  }

  // MARK: - Updating

  /// Downloads, checks and installs `release`, then relaunches Lens.
  func install(_ release: Release) {
    if case .updating = state {
      return
    }
    guard let url = URL(string: release.url), AppUpdate.isAllowedDownload(release.url) else {
      state = .failed("The download link wasn't from Lens's GitHub releases.")
      return
    }
    let appURL = Bundle.main.bundleURL
    guard FileManager.default.isWritableFile(atPath: appURL.deletingLastPathComponent().path) else {
      state = .failed("Lens can't write to \(appURL.deletingLastPathComponent().path).")
      return
    }
    state = .updating(release)
    Self.session.downloadTask(with: url) { [weak self] location, response, error in
      // The downloaded file is deleted when this handler returns, so do the work here, off the
      // main thread, and report back.
      let result: Result<URL, UpdateError>
      if let location = location, error == nil, (response as? HTTPURLResponse)?.statusCode == 200 {
        result = LensUpdater.prepare(download: location, release: release)
      } else {
        result = .failure(UpdateError("The download didn't finish. Check your connection and try again."))
      }
      DispatchQueue.main.async {
        switch result {
        case .success(let newApp):
          self?.replaceAndRelaunch(appURL: appURL, with: newApp)
        case .failure(let failure):
          self?.state = .failed(failure.message)
        }
      }
    }.resume()
  }

  struct UpdateError: Error {
    let message: String
    init(_ message: String) { self.message = message }
  }

  /// Checks the zip, unpacks it and checks the app inside. Returns the unpacked app.
  private static func prepare(download: URL, release: Release) -> Result<URL, UpdateError> {
    let fileManager = FileManager.default
    let work = fileManager.temporaryDirectory.appendingPathComponent("LensUpdate-\(UUID().uuidString)")
    do {
      try fileManager.createDirectory(at: work, withIntermediateDirectories: true)
      let zip = work.appendingPathComponent("Lens.zip")
      try fileManager.moveItem(at: download, to: zip)

      let data = try Data(contentsOf: zip, options: .mappedIfSafe)
      let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      guard digest == release.sha256.lowercased() else {
        return .failure(UpdateError("The download didn't match its checksum, so Lens left your copy alone."))
      }

      let unpacked = work.appendingPathComponent("unpacked")
      guard run("/usr/bin/ditto", ["-x", "-k", zip.path, unpacked.path]) else {
        return .failure(UpdateError("Lens couldn't unzip the download."))
      }
      let newApp = unpacked.appendingPathComponent("Lens.app")
      guard fileManager.fileExists(atPath: newApp.path),
        let bundle = Bundle(url: newApp),
        bundle.bundleIdentifier == Bundle.main.bundleIdentifier
      else {
        return .failure(UpdateError("The download didn't contain Lens."))
      }
      let newVersion = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
      guard newVersion == release.version else {
        return .failure(UpdateError("The download was version \(newVersion), not \(release.version)."))
      }
      guard isSignedLikeThisApp(newApp) else {
        return .failure(UpdateError(
          "The new version isn't signed the same way as this copy, so macOS would ask for Accessibility again."))
      }
      _ = run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", newApp.path])
      return .success(newApp)
    } catch {
      return .failure(UpdateError("Lens couldn't prepare the update (\(error.localizedDescription))."))
    }
  }

  /// True when the app at `url` satisfies the running app's designated requirement: the same bundle
  /// identifier, signed by the same certificate. That is also what macOS checks before it lets an
  /// updated app keep its Accessibility permission. An ad-hoc signed copy (a local build, or Lens
  /// 0.1.x) only accepts itself, so it can't update this way and is sent to the install command.
  private static func isSignedLikeThisApp(_ url: URL) -> Bool {
    var selfCode: SecCode?
    guard SecCodeCopySelf(SecCSFlags(), &selfCode) == errSecSuccess, let running = selfCode else {
      return false
    }
    var selfStatic: SecStaticCode?
    guard SecCodeCopyStaticCode(running, SecCSFlags(), &selfStatic) == errSecSuccess, let runningStatic = selfStatic
    else {
      return false
    }
    var requirement: SecRequirement?
    guard SecCodeCopyDesignatedRequirement(runningStatic, SecCSFlags(), &requirement) == errSecSuccess,
      let designated = requirement
    else {
      return false
    }
    var newCode: SecStaticCode?
    guard SecStaticCodeCreateWithPath(url as CFURL, SecCSFlags(), &newCode) == errSecSuccess, let candidate = newCode
    else {
      return false
    }
    let flags = SecCSFlags(rawValue: UInt32(kSecCSCheckAllArchitectures) | UInt32(kSecCSCheckNestedCode)
      | UInt32(kSecCSStrictValidate))
    return SecStaticCodeCheckValidity(candidate, flags, designated) == errSecSuccess
  }

  /// Moves the running copy aside, puts the new one in its place and relaunches. Puts the old copy
  /// back if anything goes wrong.
  private func replaceAndRelaunch(appURL: URL, with newApp: URL) {
    let fileManager = FileManager.default
    let backup = newApp.deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Lens-previous.app")
    do {
      try fileManager.moveItem(at: appURL, to: backup)
    } catch {
      state = .failed("Lens couldn't move the current copy aside (\(error.localizedDescription)).")
      return
    }
    do {
      try fileManager.moveItem(at: newApp, to: appURL)
    } catch {
      try? fileManager.moveItem(at: backup, to: appURL)
      state = .failed("Lens couldn't put the new version in place (\(error.localizedDescription)).")
      return
    }
    // Wait for this copy to quit, then open the new one.
    let relaunch = Process()
    relaunch.executableURL = URL(fileURLWithPath: "/bin/sh")
    relaunch.arguments = [
      "-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$2\"",
      "sh", String(ProcessInfo.processInfo.processIdentifier), appURL.path,
    ]
    do {
      try relaunch.run()
    } catch {
      // The new copy is in place; it just won't open by itself.
      state = .failed("Lens updated, but couldn't restart itself. Open Lens again from Applications.")
      return
    }
    NSApp.terminate(nil)
  }

  @discardableResult
  private static func run(_ tool: String, _ arguments: [String]) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
      process.waitUntilExit()
      return process.terminationStatus == 0
    } catch {
      return false
    }
  }

  private func notify() {
    let post = { NotificationCenter.default.post(name: LensUpdater.changedNotification, object: self) }
    if Thread.isMainThread {
      post()
    } else {
      DispatchQueue.main.async(execute: post)
    }
  }
}
