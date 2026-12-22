import Carbon
import Foundation

/// Registers system-wide hot keys and reports when one is pressed. The app uses
/// `LensCarbonHotKeyRegistrar`; tests use a fake.
protocol LensHotKeyRegistrar: AnyObject {
  /// Called with the id of a registered hot key when it is pressed.
  var hotKeyPressed: ((UInt32) -> Void)? { get set }

  /// Registers a hot key under `id`. Returns false if the system refused it, usually because
  /// another app already has those keys.
  func registerHotKey(keyCode: Int, modifiers: UInt, id: UInt32) -> Bool

  /// Unregisters the hot key with `id`. Returns false if the system reported an error.
  func unregisterHotKey(id: UInt32) -> Bool
}

/// Hot keys through Carbon's `RegisterEventHotKey`, which needs no Accessibility or Input
/// Monitoring permission. Modifiers are Carbon flags.
final class LensCarbonHotKeyRegistrar: LensHotKeyRegistrar {
  /// 'ZERO', the signature Lens has always used.
  private static let signature: OSType = 0x5A45_524F

  var hotKeyPressed: ((UInt32) -> Void)?
  private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
  private var eventHandler: EventHandlerRef?

  init() {
    var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, userData -> OSStatus in
        guard let event = event, let userData = userData else {
          return OSStatus(eventNotHandledErr)
        }
        return Unmanaged<LensCarbonHotKeyRegistrar>.fromOpaque(userData).takeUnretainedValue()
          .handleHotKeyEvent(event)
      },
      1,
      &eventType,
      Unmanaged.passUnretained(self).toOpaque(),
      &eventHandler)
  }

  deinit {
    for hotKeyRef in hotKeyRefs.values {
      UnregisterEventHotKey(hotKeyRef)
    }
    if let eventHandler = eventHandler {
      RemoveEventHandler(eventHandler)
    }
  }

  func registerHotKey(keyCode: Int, modifiers: UInt, id: UInt32) -> Bool {
    var hotKeyRef: EventHotKeyRef?
    let status = RegisterEventHotKey(
      UInt32(truncatingIfNeeded: keyCode),
      UInt32(truncatingIfNeeded: modifiers),
      EventHotKeyID(signature: Self.signature, id: id),
      GetEventDispatcherTarget(),
      OptionBits(kEventHotKeyNoOptions),
      &hotKeyRef)
    guard status == noErr, let registeredHotKeyRef = hotKeyRef else {
      return false
    }
    hotKeyRefs[id] = registeredHotKeyRef
    return true
  }

  func unregisterHotKey(id: UInt32) -> Bool {
    guard let hotKeyRef = hotKeyRefs[id] else {
      return true
    }
    let status = UnregisterEventHotKey(hotKeyRef)
    guard status == noErr else {
      NSLog("Received error code %d when unregistering hot key %u", status, id)
      return false
    }
    hotKeyRefs[id] = nil
    return true
  }

  private func handleHotKeyEvent(_ event: EventRef) -> OSStatus {
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
      event,
      EventParamName(kEventParamDirectObject),
      EventParamType(typeEventHotKeyID),
      nil,
      MemoryLayout<EventHotKeyID>.size,
      nil,
      &hotKeyID)
    guard status == noErr else {
      return status
    }
    if GetEventKind(event) == UInt32(kEventHotKeyPressed) {
      hotKeyPressed?(hotKeyID.id)
    }
    return noErr
  }
}

/// Keeps the user's shortcuts registered as system-wide hot keys, runs a shortcut's action when its
/// keys are pressed, and saves every change to the shortcut storage.
///
/// Shortcuts are keyed by name; each holds one hot key id for its lifetime. While shortcuts are
/// disabled (an app on the disabled list is frontmost, or the user turned them off for an hour),
/// changes are recorded and registered once they're enabled again.
@objc(LensShortcutManager)
final class LensShortcutManager: NSObject {
  /// Posted after any shortcut is added, changed, cleared or registered again, with the manager as
  /// its object. Everything that shows shortcuts listens for this one notification.
  static let shortcutsChangedNotification = Notification.Name("LensShortcutsChangedNotification")

  private struct Registration {
    var id: UInt32
    var shortcut: LensShortcut
    var isRegistered = false
  }

  private let shortcutStorage: LensShortcutStorage
  private let hotKeyRegistrar: LensHotKeyRegistrar
  private var registrations: [String: Registration] = [:]
  /// Shortcut names in the order they were added, so storage and menus are stable.
  private var shortcutNames: [String] = []
  private var lastHotKeyID: UInt32 = 0
  private var areShortcutsEnabled = true
  /// Arrow keys held in reserve during a Center Top or Center Bottom session, by hot key id.
  private var sessionKeyCodes: [UInt32: Int] = [:]
  /// Hot key ids for session keys, well above the ids shortcuts use.
  private static let firstSessionKeyID: UInt32 = 0x7000_0000

  /// Called with the virtual key code when one of the session keys is pressed.
  var sessionKeyPressed: ((Int) -> Void)?

  init(shortcutStorage: LensShortcutStorage, hotKeyRegistrar: LensHotKeyRegistrar) {
    self.shortcutStorage = shortcutStorage
    self.hotKeyRegistrar = hotKeyRegistrar
    super.init()
    hotKeyRegistrar.hotKeyPressed = { [weak self] id in
      self?.hotKeyPressed(id: id)
    }
  }

  @objc(initWithShortcutStorage:)
  convenience init(shortcutStorage: LensShortcutStorage) {
    self.init(shortcutStorage: shortcutStorage, hotKeyRegistrar: LensCarbonHotKeyRegistrar())
  }

  /// Adds shortcuts, skipping any whose name is already managed.
  @objc(manageShortcuts:)
  func manageShortcuts(_ shortcuts: [LensShortcut]) {
    for shortcut in shortcuts {
      guard let shortcutName = shortcut.shortcutName else {
        continue
      }
      guard registrations[shortcutName] == nil else {
        NSLog("Unable to add shortcut %@ as it already exists.", shortcutName)
        continue
      }
      lastHotKeyID += 1
      let registration = Registration(id: lastHotKeyID, shortcut: shortcut)
      registrations[shortcutName] = areShortcutsEnabled ? register(registration) : registration
      shortcutNames.append(shortcutName)
    }
    shortcutsDidChange()
  }

  /// Replaces the keys of the managed shortcut with the same name. A shortcut without an action
  /// keeps the existing one's.
  func updateShortcut(_ shortcut: LensShortcut) {
    updateShortcuts([shortcut])
  }

  /// Updates several shortcuts at once. Every old hot key is given back before the new ones are
  /// registered, so shortcuts can trade keys with each other.
  func updateShortcuts(_ shortcuts: [LensShortcut]) {
    var updatedNames: [String] = []
    for shortcut in shortcuts {
      guard let shortcutName = shortcut.shortcutName, var registration = registrations[shortcutName] else {
        NSLog("Unable to update shortcut %@ as it does not exist.", shortcut.shortcutName ?? "")
        continue
      }
      guard unregister(&registration) else {
        NSLog("Unable to unregister the hot key for shortcut %@", shortcutName)
        continue
      }
      registration.shortcut = shortcut.copy(
        shortcutAction: shortcut.shortcutAction ?? registration.shortcut.shortcutAction)
      registrations[shortcutName] = registration
      updatedNames.append(shortcutName)
    }
    guard !updatedNames.isEmpty else {
      return
    }
    if areShortcutsEnabled {
      updatedNames.forEach(registerShortcut(named:))
    }
    shortcutsDidChange()
  }

  /// Removes the keys from the managed shortcut with the same name, keeping its action.
  @objc(clearShortcut:)
  func clearShortcut(_ shortcut: LensShortcut) {
    guard let shortcutName = shortcut.shortcutName, var registration = registrations[shortcutName] else {
      NSLog("Unable to clear shortcut %@ as it does not exist.", shortcut.shortcutName ?? "")
      return
    }
    if areShortcutsEnabled {
      guard unregister(&registration) else {
        NSLog("Unable to unregister the hot key for shortcut %@", shortcutName)
        return
      }
    }
    registration.shortcut = Self.clearedCopy(of: registration.shortcut)
    registrations[shortcutName] = registration
    shortcutsDidChange()
  }

  @objc func shortcuts() -> [LensShortcut] {
    shortcutNames.compactMap { registrations[$0]?.shortcut }
  }

  /// The managed shortcut with this name, or nil if there is none or it's cleared.
  @objc(shortcutForShortcutName:)
  func shortcut(forShortcutName shortcutName: String) -> LensShortcut? {
    guard let shortcut = registrations[shortcutName]?.shortcut, !shortcut.isClearedShortcut() else {
      return nil
    }
    return shortcut
  }

  /// Whether any managed shortcut uses the same keys.
  @objc(doesShortcutExist:)
  func doesShortcutExist(_ shortcut: LensShortcut) -> Bool {
    registrations.values.contains { $0.shortcut.isEqual(to: shortcut) }
  }

  @objc func registerShortcuts() {
    guard !areShortcutsEnabled else {
      return
    }
    shortcutNames.forEach(registerShortcut(named:))
    areShortcutsEnabled = true
    // Registering clears any shortcut the system refuses, so whoever shows them needs to know.
    NotificationCenter.default.post(name: Self.shortcutsChangedNotification, object: self)
  }

  @objc func unregisterShortcuts() {
    guard areShortcutsEnabled else {
      return
    }
    endSessionKeys()
    for shortcutName in shortcutNames {
      if var registration = registrations[shortcutName] {
        _ = unregister(&registration)
        registrations[shortcutName] = registration
      }
    }
    areShortcutsEnabled = false
  }

  /// While a Center Top or Center Bottom session runs, makes sure ← → ↑ ↓ with `modifiers` (Carbon
  /// flags) reach Lens even when no shortcut uses them, so they can resize the window. Keys a
  /// shortcut already uses are left to that shortcut, whose press carries the key code anyway.
  func beginSessionKeys(modifiers: UInt) {
    endSessionKeys()
    guard areShortcutsEnabled, modifiers != 0 else {
      return
    }
    for arrow in [ArrowKey.left, .right, .up, .down] {
      let usedByShortcut = registrations.values.contains {
        $0.isRegistered && $0.shortcut.shortcutKeyCode == arrow.keyCode && $0.shortcut.shortcutModifiers == modifiers
      }
      if usedByShortcut {
        continue
      }
      let id = Self.firstSessionKeyID + UInt32(arrow.keyCode)
      if hotKeyRegistrar.registerHotKey(keyCode: arrow.keyCode, modifiers: modifiers, id: id) {
        sessionKeyCodes[id] = arrow.keyCode
      }
    }
  }

  /// Gives back the keys taken by `beginSessionKeys`.
  func endSessionKeys() {
    for id in sessionKeyCodes.keys {
      _ = hotKeyRegistrar.unregisterHotKey(id: id)
    }
    sessionKeyCodes = [:]
  }

  private func shortcutsDidChange() {
    shortcutStorage.storeShortcuts(shortcuts())
    NotificationCenter.default.post(name: Self.shortcutsChangedNotification, object: self)
  }

  private func registerShortcut(named shortcutName: String) {
    if let registration = registrations[shortcutName] {
      registrations[shortcutName] = register(registration)
    }
  }

  /// Registers the hot key. If the system refuses it, the shortcut is cleared so the settings window
  /// shows it as unset.
  private func register(_ registration: Registration) -> Registration {
    let shortcut = registration.shortcut
    guard !registration.isRegistered, !shortcut.isClearedShortcut() else {
      return registration
    }
    var registered = registration
    if hotKeyRegistrar.registerHotKey(
      keyCode: shortcut.shortcutKeyCode, modifiers: shortcut.shortcutModifiers, id: registration.id)
    {
      registered.isRegistered = true
    } else {
      NSLog("There was a problem registering shortcut %@.", shortcut.shortcutName ?? "")
      registered.shortcut = Self.clearedCopy(of: shortcut)
    }
    return registered
  }

  private func unregister(_ registration: inout Registration) -> Bool {
    guard registration.isRegistered else {
      return true
    }
    guard hotKeyRegistrar.unregisterHotKey(id: registration.id) else {
      return false
    }
    registration.isRegistered = false
    return true
  }

  private func hotKeyPressed(id: UInt32) {
    if let keyCode = sessionKeyCodes[id] {
      sessionKeyPressed?(keyCode)
      return
    }
    guard let registration = registrations.values.first(where: { $0.id == id }) else {
      NSLog("Unable to handle hot key %u: no shortcut is registered under it.", id)
      return
    }
    registration.shortcut.triggerShortcutAction()
  }

  private static func clearedCopy(of shortcut: LensShortcut) -> LensShortcut {
    LensShortcut(
      shortcutName: shortcut.shortcutName, shortcutKeyCode: -1, shortcutModifiers: 0,
      shortcutAction: shortcut.shortcutAction)
  }
}
