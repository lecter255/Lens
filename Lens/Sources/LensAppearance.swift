import AppKit
import Foundation

/// Applies the user's light, dark or system appearance to the whole app, the snap HUD included.
///
/// The choice is stored in user defaults under `AppearancePreference.defaultsKey`. Nothing stored
/// means "Match System", which leaves `NSApp.appearance` nil so AppKit follows the system setting
/// and switches automatically when it changes.
public final class LensAppearance: NSObject {
  public static let shared = LensAppearance()

  private let userDefaults: UserDefaults
  private var defaultsObserver: NSObjectProtocol?
  private var applied: AppearancePreference?

  init(userDefaults: UserDefaults = .standard) {
    self.userDefaults = userDefaults
    super.init()
  }

  deinit {
    if let defaultsObserver = defaultsObserver {
      NotificationCenter.default.removeObserver(defaultsObserver)
    }
  }

  /// Applies the stored preference now and again whenever it changes.
  public func start() {
    apply()
    guard defaultsObserver == nil else {
      return
    }
    defaultsObserver = NotificationCenter.default.addObserver(
      forName: UserDefaults.didChangeNotification, object: userDefaults, queue: .main
    ) { [weak self] _ in
      self?.apply()
    }
  }

  var preference: AppearancePreference {
    get { AppearancePreference(storedValue: userDefaults.string(forKey: AppearancePreference.defaultsKey)) }
    set {
      if newValue == .system {
        userDefaults.removeObject(forKey: AppearancePreference.defaultsKey)
      } else {
        userDefaults.set(newValue.rawValue, forKey: AppearancePreference.defaultsKey)
      }
      apply()
    }
  }

  private func apply() {
    let preference = self.preference
    guard preference != applied else {
      return
    }
    applied = preference
    switch preference {
    case .system:
      NSApp.appearance = nil
    case .light:
      NSApp.appearance = NSAppearance(named: .aqua)
    case .dark:
      NSApp.appearance = NSAppearance(named: .darkAqua)
    }
  }
}
