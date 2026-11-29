import Cocoa

/// App-wide helpers: the version string, registering default settings, and two confirmation alerts.
@objc(SpectacleUtilities)
final class SpectacleUtilities: NSObject {
  @objc static var applicationVersion: String {
    let info = Bundle.main.infoDictionary
    return (info?["CFBundleShortVersionString"] ?? info?["CFBundleVersion"]) as? String ?? ""
  }

  /// Registers the settings in the bundle's `Defaults.plist` as user defaults.
  @objc(registerDefaultsForBundle:)
  static func registerDefaults(for bundle: Bundle) {
    guard let url = bundle.url(forResource: "Defaults", withExtension: "plist"),
      let defaults = NSDictionary(contentsOf: url) as? [String: Any]
    else {
      return
    }
    UserDefaults.standard.register(defaults: defaults)
  }

  /// Explains that the app keeps running without its menu bar icon. `callback` gets whether the user
  /// confirmed and whether they ticked "Do not show this message again".
  @objc(displayRunningInBackgroundAlertWithCallback:)
  static func displayRunningInBackgroundAlert(callback: (Bool, Bool) -> Void) {
    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.showsSuppressionButton = true
    alert.messageText = NSLocalizedString(
      "AlertMessageTextRunningInBackground",
      comment: "The message text of the alert displayed when prompting to run Spectacle in the background")
    alert.informativeText = NSLocalizedString(
      "AlertInformativeTextRunningInBackground",
      comment: "The informative text of the alert displayed when prompting to run Spectacle in the background")
    addYesNoButtons(to: alert)
    let response = alert.runModal()
    let isSuppressed = alert.suppressionButton?.state == .on
    switch response {
    case .alertFirstButtonReturn:
      callback(true, isSuppressed)
    case .alertSecondButtonReturn:
      callback(false, isSuppressed)
    default:
      break
    }
  }

  /// Asks before restoring the default shortcuts, and calls `callback` if the user confirms.
  @objc(displayRestoreDefaultsAlertWithConfirmationCallback:)
  static func displayRestoreDefaultsAlert(confirmationCallback callback: () -> Void) {
    let alert = NSAlert()
    alert.messageText = NSLocalizedString(
      "AlertMessageTextRestoreDefaults",
      comment: "The message text of the alert displayed when prompting to restore Spectacle's default shortcuts")
    alert.informativeText = NSLocalizedString(
      "AlertInformativeTextRestoreDefaults",
      comment: "The informative text of the alert displayed when prompting to restore Spectacle's default shortcuts")
    addYesNoButtons(to: alert)
    if alert.runModal() == .alertFirstButtonReturn {
      callback()
    }
  }

  private static func addYesNoButtons(to alert: NSAlert) {
    alert.addButton(
      withTitle: NSLocalizedString("ButtonLabelAffirmative", comment: "The button label used in the affirmative"))
    alert.addButton(
      withTitle: NSLocalizedString("ButtonLabelNegative", comment: "The button label used in the negative"))
  }
}
