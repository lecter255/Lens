/// The rules behind Lens's update check: which of two version numbers is newer, and which links a
/// release description may point at. The app does the networking; these are kept here so they can be
/// tested on any platform.
public enum AppUpdate {
  /// The only place an update may be downloaded from: this repository's GitHub Releases. Release
  /// downloads on github.com get through company networks that block raw.githubusercontent.com.
  public static let releaseDownloadPrefix = "https://github.com/lecter255/Lens/releases/download/"
  /// The only pages "What's new" may open.
  public static let releasePagePrefix = "https://github.com/lecter255/Lens/releases/"
  /// The small file the update check fetches. The Release workflow attaches it to every release.
  public static let latestReleaseInfoURL = "https://github.com/lecter255/Lens/releases/latest/download/latest.json"

  /// True when `candidate` is a later version than `current`. Versions look like "0.4.0" or
  /// "0.4.0-beta.2". A release beats a prerelease of the same number. Anything that doesn't parse
  /// is never offered as an update.
  public static func isNewer(_ candidate: String, than current: String) -> Bool {
    guard let new = Version(candidate), let old = Version(current) else {
      return false
    }
    return new > old
  }

  /// True when `url` is a download from this repository's GitHub Releases.
  public static func isAllowedDownload(_ url: String) -> Bool {
    url.hasPrefix(releaseDownloadPrefix) && !url.contains("..")
  }

  /// True when `url` is a page under this repository's GitHub Releases.
  public static func isAllowedReleasePage(_ url: String) -> Bool {
    url.hasPrefix(releasePagePrefix) && !url.contains("..")
  }

  /// A version number such as 1.2.3 or 1.2.3-beta.4. A leading "v" is allowed.
  public struct Version: Comparable {
    public var numbers: [Int]
    /// The part after "-", split at dots, or empty for a release.
    public var prerelease: [String]

    public init?(_ text: String) {
      var text = Substring(text)
      if text.first == "v" || text.first == "V" {
        text = text.dropFirst()
      }
      // Build metadata after "+" doesn't affect ordering.
      if let plus = text.firstIndex(of: "+") {
        text = text[..<plus]
      }
      var core = text
      var pre: [String] = []
      if let dash = text.firstIndex(of: "-") {
        core = text[..<dash]
        let suffix = text[text.index(after: dash)...]
        guard !suffix.isEmpty else {
          return nil
        }
        pre = suffix.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard pre.allSatisfy({ !$0.isEmpty }) else {
          return nil
        }
      }
      let parts = core.split(separator: ".", omittingEmptySubsequences: false)
      guard (1...4).contains(parts.count) else {
        return nil
      }
      var numbers: [Int] = []
      for part in parts {
        guard !part.isEmpty, part.allSatisfy({ $0 >= "0" && $0 <= "9" }), let number = Int(part) else {
          return nil
        }
        numbers.append(number)
      }
      self.numbers = numbers
      self.prerelease = pre
    }

    public static func < (lhs: Version, rhs: Version) -> Bool {
      let count = max(lhs.numbers.count, rhs.numbers.count)
      for index in 0..<count {
        let left = index < lhs.numbers.count ? lhs.numbers[index] : 0
        let right = index < rhs.numbers.count ? rhs.numbers[index] : 0
        if left != right {
          return left < right
        }
      }
      // Same number: a prerelease comes before the release.
      switch (lhs.prerelease.isEmpty, rhs.prerelease.isEmpty) {
      case (true, true): return false
      case (false, true): return true
      case (true, false): return false
      case (false, false): break
      }
      for (left, right) in zip(lhs.prerelease, rhs.prerelease) where left != right {
        switch (Int(left), Int(right)) {
        case let (l?, r?): return l < r
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return left < right
        }
      }
      return lhs.prerelease.count < rhs.prerelease.count
    }

    public static func == (lhs: Version, rhs: Version) -> Bool {
      !(lhs < rhs) && !(rhs < lhs)
    }
  }
}
