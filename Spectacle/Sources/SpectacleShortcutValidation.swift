import Carbon
import Foundation

/// Decides whether a newly recorded shortcut can be used.
@objc(SpectacleShortcutValidator)
protocol SpectacleShortcutValidator: NSObjectProtocol {
  @objc(isShortcutValid:shortcutManager:)
  func isShortcutValid(_ shortcut: SpectacleShortcut, shortcutManager: SpectacleShortcutManager) -> Bool
}

/// Rejects a shortcut that another Lens action already uses.
@objc(SpectacleRegisteredShortcutValidator)
final class SpectacleRegisteredShortcutValidator: NSObject, SpectacleShortcutValidator {
  func isShortcutValid(_ shortcut: SpectacleShortcut, shortcutManager: SpectacleShortcutManager) -> Bool {
    !shortcutManager.doesShortcutExist(shortcut)
  }
}

/// Checks a recorded shortcut against the enabled system-wide shortcuts (System Settings ›
/// Keyboard › Keyboard Shortcuts) and then against its validators. On failure, the error's
/// description and recovery suggestion are ready to show in an alert.
@objc(SpectacleShortcutValidation)
final class SpectacleShortcutValidation: NSObject {
  private let shortcutManager: SpectacleShortcutManager
  private let validators: [SpectacleShortcutValidator]
  private let systemShortcuts: () -> [(keyCode: Int, modifiers: UInt)]

  /// `systemShortcuts` is for tests; the app reads the enabled system-wide shortcuts.
  init(
    shortcutManager: SpectacleShortcutManager,
    validators: [SpectacleShortcutValidator],
    systemShortcuts: @escaping () -> [(keyCode: Int, modifiers: UInt)]
  ) {
    self.shortcutManager = shortcutManager
    self.validators = validators
    self.systemShortcuts = systemShortcuts
    super.init()
  }

  @objc(initWithShortcutManager:validators:)
  convenience init(shortcutManager: SpectacleShortcutManager, validators: [SpectacleShortcutValidator]) {
    self.init(
      shortcutManager: shortcutManager, validators: validators,
      systemShortcuts: SpectacleShortcutValidation.enabledSystemShortcuts)
  }

  /// Throws an error ready for an alert if the shortcut can't be used.
  @objc(isShortcutValid:error:)
  func validate(_ shortcut: SpectacleShortcut) throws {
    if systemShortcuts().contains(where: {
      shortcut.shortcutKeyCode == $0.keyCode && shortcut.containsModifiers($0.modifiers)
    }) {
      throw Self.error(
        shortcut: shortcut,
        recoverySuggestion: NSLocalizedString(
          "AlertInformativeTextSystemWideShortcutAlreadyUsed",
          comment: "The informative text of the alert displayed when a system-wide shortcut is already in use"))
    }
    if validators.contains(where: { !$0.isShortcutValid(shortcut, shortcutManager: shortcutManager) }) {
      throw Self.error(
        shortcut: shortcut,
        recoverySuggestion: NSLocalizedString(
          "AlertInformativeTextShortcutAlreadyInUse",
          comment: "The informative text of the alert displayed when a shortcut is already in use"))
    }
  }

  /// The enabled system-wide shortcuts, with Carbon modifiers. Empty if they can't be read.
  static func enabledSystemShortcuts() -> [(keyCode: Int, modifiers: UInt)] {
    var hotKeysReference: Unmanaged<CFArray>?
    guard CopySymbolicHotKeys(&hotKeysReference) == noErr,
      let hotKeys = hotKeysReference?.takeRetainedValue() as? [[String: Any]]
    else {
      return []
    }
    return hotKeys.compactMap { hotKey -> (keyCode: Int, modifiers: UInt)? in
      guard (hotKey[kHISymbolicHotKeyEnabled as String] as? Bool) == true else {
        return nil
      }
      return (
        keyCode: (hotKey[kHISymbolicHotKeyCode as String] as? Int) ?? 0,
        modifiers: (hotKey[kHISymbolicHotKeyModifiers as String] as? UInt) ?? 0
      )
    }
  }

  private static func error(shortcut: SpectacleShortcut, recoverySuggestion: String) -> NSError {
    let description = NSLocalizedString(
      "AlertMessageTextShortcutValidationError",
      comment: "The message text of the alert displayed when a shortcut is invalid")
    let shortcutString = shortcut.displayString()
    return NSError(
      domain: NSCocoaErrorDomain,
      code: 0,
      userInfo: [
        NSLocalizedDescriptionKey: String(format: description, shortcutString),
        NSLocalizedRecoverySuggestionErrorKey: String(format: recoverySuggestion, shortcutString),
        NSLocalizedRecoveryOptionsErrorKey: [
          NSLocalizedString("ButtonLabelAffirmative", comment: "The button label used in the affirmative")
        ],
      ])
  }
}
