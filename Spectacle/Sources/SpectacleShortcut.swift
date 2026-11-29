import AppKit
import Carbon

/// What a shortcut does when its keys are pressed.
typealias SpectacleShortcutAction = (SpectacleShortcut) -> Void

/// A keyboard shortcut: a named action bound to a key code and modifiers. Modifiers are stored as
/// Carbon flags (`cmdKey`, `optionKey`, …), which the hotkey API uses; Cocoa flags passed in are
/// converted.
///
/// Two shortcuts are equal when they use the same keys, whatever their names.
@objc(SpectacleShortcut)
final class SpectacleShortcut: NSObject, NSCoding {
  @objc let shortcutName: String?
  /// The virtual key code, or -1 for a cleared shortcut.
  @objc let shortcutKeyCode: Int
  @objc let shortcutModifiers: UInt
  @objc let shortcutAction: SpectacleShortcutAction?

  @objc(initWithShortcutName:shortcutKeyCode:shortcutModifiers:shortcutAction:)
  init(shortcutName: String?, shortcutKeyCode: Int, shortcutModifiers: UInt, shortcutAction: SpectacleShortcutAction?) {
    self.shortcutName = shortcutName
    self.shortcutKeyCode = shortcutKeyCode
    self.shortcutModifiers = SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(shortcutModifiers)
    self.shortcutAction = shortcutAction
    super.init()
  }

  @objc(initWithShortcutName:shortcutKeyCode:shortcutModifiers:)
  convenience init(shortcutName: String?, shortcutKeyCode: Int, shortcutModifiers: UInt) {
    self.init(
      shortcutName: shortcutName, shortcutKeyCode: shortcutKeyCode, shortcutModifiers: shortcutModifiers,
      shortcutAction: nil)
  }

  /// A shortcut from a key binding such as `"alt+cmd+left"`. A nil or unreadable key binding makes
  /// a cleared shortcut.
  @objc(initWithShortcutName:shortcutKeyBinding:shortcutAction:)
  convenience init(shortcutName: String?, shortcutKeyBinding: String?, shortcutAction: SpectacleShortcutAction?) {
    self.init(
      shortcutName: shortcutName,
      shortcutKeyCode: SpectacleShortcutKeyBindings.keyCode(forKeyBinding: shortcutKeyBinding) ?? -1,
      shortcutModifiers: SpectacleShortcutKeyBindings.modifiers(forKeyBinding: shortcutKeyBinding) ?? 0,
      shortcutAction: shortcutAction)
  }

  @objc(initWithShortcutName:shortcutKeyBinding:)
  convenience init(shortcutName: String?, shortcutKeyBinding: String?) {
    self.init(shortcutName: shortcutName, shortcutKeyBinding: shortcutKeyBinding, shortcutAction: nil)
  }

  /// Reads the legacy keyed-archive format (see `SpectacleShortcutUserDefaultsStorage`).
  required convenience init?(coder: NSCoder) {
    self.init(
      shortcutName: coder.decodeObject(forKey: "name") as? String,
      shortcutKeyCode: coder.decodeInteger(forKey: "keyCode"),
      shortcutModifiers: UInt(truncatingIfNeeded: coder.decodeInteger(forKey: "modifiers")))
  }

  func encode(with coder: NSCoder) {
    coder.encode(shortcutName, forKey: "name")
    coder.encode(shortcutKeyCode, forKey: "keyCode")
    coder.encode(Int(truncatingIfNeeded: shortcutModifiers), forKey: "modifiers")
  }

  /// The same keys with a different action.
  @objc(copyWithShortcutAction:)
  func copy(shortcutAction: SpectacleShortcutAction?) -> SpectacleShortcut {
    SpectacleShortcut(
      shortcutName: shortcutName, shortcutKeyCode: shortcutKeyCode, shortcutModifiers: shortcutModifiers,
      shortcutAction: shortcutAction)
  }

  /// The key binding for storage, such as `"alt+cmd+left"`, or nil for a cleared shortcut.
  @objc var shortcutKeyBinding: String? {
    SpectacleShortcutKeyBindings.keyBinding(for: self)
  }

  /// The `WindowAction` raw value this shortcut performs.
  @objc var windowAction: String {
    guard let shortcutName = shortcutName else {
      return Self.noWindowAction
    }
    return Self.windowActionsByShortcutName[shortcutName] ?? Self.noWindowAction
  }

  static let noWindowAction = "SpectacleWindowActionNone"

  private static let windowActionsByShortcutName: [String: String] = [
    "MoveToCenter": WindowAction.center.rawValue,
    "MoveToFullscreen": WindowAction.fullscreen.rawValue,
    "MoveToLeftHalf": WindowAction.leftHalf.rawValue,
    "MoveToRightHalf": WindowAction.rightHalf.rawValue,
    "MoveToTopHalf": WindowAction.topHalf.rawValue,
    "MoveToBottomHalf": WindowAction.bottomHalf.rawValue,
    "MoveToUpperLeft": WindowAction.upperLeft.rawValue,
    "MoveToLowerLeft": WindowAction.lowerLeft.rawValue,
    "MoveToUpperRight": WindowAction.upperRight.rawValue,
    "MoveToLowerRight": WindowAction.lowerRight.rawValue,
    "MoveToNextDisplay": WindowAction.nextDisplay.rawValue,
    "MoveToPreviousDisplay": WindowAction.previousDisplay.rawValue,
    "MoveToNextThird": WindowAction.nextThird.rawValue,
    "MoveToPreviousThird": WindowAction.previousThird.rawValue,
    "MakeLarger": WindowAction.larger.rawValue,
    "MakeSmaller": WindowAction.smaller.rawValue,
    "MoveToLeftSixty": WindowAction.leftSixty.rawValue,
    "MoveToRightForty": WindowAction.rightForty.rawValue,
    "MoveToCenterSeventy": WindowAction.centerSeventy.rawValue,
    "MoveToReadingColumn": WindowAction.readingColumn.rawValue,
    "MoveToCustom1": WindowAction.custom1.rawValue,
    "MoveToCustom2": WindowAction.custom2.rawValue,
    "MoveToCustom3": WindowAction.custom3.rawValue,
    "ShowLayoutPanel": LensCommand.showLayoutPanel.rawValue,
    "RestoreWorkspace1": LensCommand.restoreWorkspace1.rawValue,
    "RestoreWorkspace2": LensCommand.restoreWorkspace2.rawValue,
    "RestoreWorkspace3": LensCommand.restoreWorkspace3.rawValue,
    "SaveWorkspace1": LensCommand.saveWorkspace1.rawValue,
    "SaveWorkspace2": LensCommand.saveWorkspace2.rawValue,
    "SaveWorkspace3": LensCommand.saveWorkspace3.rawValue,
    "ShowGridOverlay": LensCommand.showGridOverlay.rawValue,
    "FocusLeft": LensCommand.focusLeft.rawValue,
    "FocusRight": LensCommand.focusRight.rawValue,
    "FocusUp": LensCommand.focusUp.rawValue,
    "FocusDown": LensCommand.focusDown.rawValue,
    "UndoLastMove": SpectacleWindowPositionManager.undoAction,
    "RedoLastMove": SpectacleWindowPositionManager.redoAction,
  ]

  @objc func triggerShortcutAction() {
    shortcutAction?(self)
  }

  @objc func isClearedShortcut() -> Bool {
    shortcutKeyCode == -1 || (shortcutKeyCode == 0 && shortcutModifiers == 0)
  }

  /// The shortcut as menus show it, such as "⌥⌘←".
  @objc func displayString() -> String {
    SpectacleShortcutTranslations.translate(self)
  }

  override func isEqual(_ object: Any?) -> Bool {
    guard let shortcut = object as? SpectacleShortcut else {
      return false
    }
    return isEqual(to: shortcut)
  }

  override var hash: Int {
    shortcutKeyCode.hashValue ^ shortcutModifiers.hashValue
  }

  @objc(isEqualToShortcut:)
  func isEqual(to shortcut: SpectacleShortcut) -> Bool {
    shortcut === self
      || (shortcut.shortcutKeyCode == shortcutKeyCode && shortcut.shortcutModifiers == shortcutModifiers)
  }

  /// Whether the shortcut's modifiers are exactly `modifiers` (Cocoa or Carbon flags). An exact
  /// match, because it detects clashes with system-wide shortcuts, where ⌘Space and ⌥⌘Space don't
  /// conflict.
  @objc(containsModifiers:)
  func containsModifiers(_ modifiers: UInt) -> Bool {
    shortcutModifiers == SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(modifiers)
  }

  /// Whether `modifiers` (Cocoa flags) include at least one of ⌃⌥⇧⌘.
  @objc(validCocoaModifiers:)
  static func validCocoaModifiers(_ modifiers: UInt) -> Bool {
    !NSEvent.ModifierFlags(rawValue: modifiers).intersection([.option, .command, .control, .shift]).isEmpty
  }
}

/// Converts between shortcuts and the key bindings `Shortcuts.json` stores, such as
/// `"ctrl+alt+shift+right"`. Parsing ignores case and whitespace and accepts long modifier names
/// (`command`, `option`, `control`); writing uses the short ones.
enum SpectacleShortcutKeyBindings {
  static func keyCode(forKeyBinding keyBinding: String?) -> Int? {
    guard
      let keyCodeComponent = keyBinding?.components(separatedBy: "+").last?
        .trimmingCharacters(in: .whitespacesAndNewlines),
      !keyCodeComponent.isEmpty
    else {
      return nil
    }
    let normalizedKeyCodeComponent = keyCodeComponent.uppercased()
    return namedKeyCodes[normalizedKeyCodeComponent] ?? characterKeyCodes[normalizedKeyCodeComponent]
  }

  static func modifiers(forKeyBinding keyBinding: String?) -> UInt? {
    guard let keyBindingComponents = keyBinding?.components(separatedBy: "+"), keyBindingComponents.count >= 2 else {
      return nil
    }
    return keyBindingComponents.dropLast().reduce(0) { modifiers, modifierComponent in
      let normalizedModifierComponent = modifierComponent.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
      return modifiers | (carbonModifiers[normalizedModifierComponent] ?? 0)
    }
  }

  static func keyBinding(for shortcut: SpectacleShortcut) -> String? {
    guard !shortcut.isClearedShortcut(), let keyCodeComponent = keyCodeComponent(forKeyCode: shortcut.shortcutKeyCode)
    else {
      return nil
    }
    let modifiers = shortcut.shortcutModifiers
    var components: [String] = []
    if modifiers & UInt(controlKey) != 0 { components.append("ctrl") }
    if modifiers & UInt(optionKey) != 0 { components.append("alt") }
    if modifiers & UInt(shiftKey) != 0 { components.append("shift") }
    if modifiers & UInt(cmdKey) != 0 { components.append("cmd") }
    components.append(keyCodeComponent.lowercased())
    return components.joined(separator: "+")
  }

  private static func keyCodeComponent(forKeyCode keyCode: Int) -> String? {
    namedKeyCodeComponents[keyCode] ?? characterKeyCodeComponents[keyCode]
  }

  private static let characterKeyCodeComponents: [Int: String] = [
    kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
    kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
    kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E",
    kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J",
    kVK_ANSI_K: "K", kVK_ANSI_L: "L", kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O",
    kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
    kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X", kVK_ANSI_Y: "Y",
    kVK_ANSI_Z: "Z",
    kVK_ANSI_Equal: "=", kVK_ANSI_Minus: "-", kVK_ANSI_RightBracket: "]", kVK_ANSI_LeftBracket: "[",
    kVK_ANSI_Quote: "'", kVK_ANSI_Semicolon: ";", kVK_ANSI_Backslash: "\\", kVK_ANSI_Comma: ",",
    kVK_ANSI_Slash: "/", kVK_ANSI_Period: ".", kVK_ANSI_Grave: "`",
  ]

  private static let characterKeyCodes = Dictionary(
    characterKeyCodeComponents.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })

  private static let namedKeyCodes: [String: Int] = [
    "F1": kVK_F1, "F2": kVK_F2, "F3": kVK_F3, "F4": kVK_F4, "F5": kVK_F5,
    "F6": kVK_F6, "F7": kVK_F7, "F8": kVK_F8, "F9": kVK_F9, "F10": kVK_F10,
    "F11": kVK_F11, "F12": kVK_F12, "F13": kVK_F13, "F14": kVK_F14, "F15": kVK_F15,
    "F16": kVK_F16, "F17": kVK_F17, "F18": kVK_F18, "F19": kVK_F19, "F20": kVK_F20,

    "KEYPADDECIMAL": kVK_ANSI_KeypadDecimal,
    "KEYPADMULTIPLY": kVK_ANSI_KeypadMultiply,
    "KEYPADPLUS": kVK_ANSI_KeypadPlus,
    "KEYPADCLEAR": kVK_ANSI_KeypadClear,
    "KEYPADDIVIDE": kVK_ANSI_KeypadDivide,
    "KEYPADENTER": kVK_ANSI_KeypadEnter,
    "KEYPADMINUS": kVK_ANSI_KeypadMinus,
    "KEYPADEQUALS": kVK_ANSI_KeypadEquals,
    "KEYPAD0": kVK_ANSI_Keypad0, "KEYPAD1": kVK_ANSI_Keypad1, "KEYPAD2": kVK_ANSI_Keypad2,
    "KEYPAD3": kVK_ANSI_Keypad3, "KEYPAD4": kVK_ANSI_Keypad4, "KEYPAD5": kVK_ANSI_Keypad5,
    "KEYPAD6": kVK_ANSI_Keypad6, "KEYPAD7": kVK_ANSI_Keypad7, "KEYPAD8": kVK_ANSI_Keypad8,
    "KEYPAD9": kVK_ANSI_Keypad9,

    "RETURN": kVK_Return,
    "TAB": kVK_Tab,
    "SPACE": kVK_Space,
    "DELETE": kVK_Delete,
    "ESCAPE": kVK_Escape,
    "COMMAND": kVK_Command,
    "SHIFT": kVK_Shift,
    "CAPSLOCK": kVK_CapsLock,
    "OPTION": kVK_Option,
    "CONTROL": kVK_Control,
    "RIGHTSHIFT": kVK_RightShift,
    "RIGHTOPTION": kVK_RightOption,
    "RIGHTCONTROL": kVK_RightControl,
    "FUNCTION": kVK_Function,
    "VOLUMEUP": kVK_VolumeUp,
    "VOLUMEDOWN": kVK_VolumeDown,
    "MUTE": kVK_Mute,
    "HELP": kVK_Help,
    "HOME": kVK_Home,
    "PAGEUP": kVK_PageUp,
    "FORWARDDELETE": kVK_ForwardDelete,
    "END": kVK_End,
    "PAGEDOWN": kVK_PageDown,
    "LEFT": kVK_LeftArrow,
    "RIGHT": kVK_RightArrow,
    "DOWN": kVK_DownArrow,
    "UP": kVK_UpArrow,
  ]

  private static let namedKeyCodeComponents = Dictionary(
    namedKeyCodes.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })

  private static let carbonModifiers: [String: UInt] = [
    "COMMAND": UInt(cmdKey), "CMD": UInt(cmdKey),
    "SHIFT": UInt(shiftKey),
    "OPTION": UInt(optionKey), "ALT": UInt(optionKey),
    "CONTROL": UInt(controlKey), "CTRL": UInt(controlKey),
  ]
}

/// Turns key codes and modifiers into what menus and the settings window show, and converts
/// modifiers between Cocoa flags (`NSEvent.ModifierFlags`) and Carbon flags (`cmdKey`, …).
@objc(SpectacleShortcutTranslations)
final class SpectacleShortcutTranslations: NSObject {
  private static let modifierPairs: [(cocoa: NSEvent.ModifierFlags, carbon: UInt, glyph: String)] = [
    (.control, UInt(controlKey), "⌃"),
    (.option, UInt(optionKey), "⌥"),
    (.shift, UInt(shiftKey), "⇧"),
    (.command, UInt(cmdKey), "⌘"),
  ]

  /// The key's label: a glyph or name for keys that don't depend on the keyboard layout, otherwise
  /// what the key types on the current layout, uppercased. "?" if it can't be worked out.
  @objc(translateKeyCode:)
  static func translateKeyCode(_ keyCode: Int) -> String {
    if let translation = layoutIndependentKeyCodeTranslations[keyCode] {
      return translation
    }
    guard let layoutData = currentKeyboardLayoutData() else {
      return "?"
    }
    var deadKeyState: UInt32 = 0
    var characters = [UniChar](repeating: 0, count: 4)
    var length = 0
    let status = layoutData.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) -> OSStatus in
      guard let keyboardLayout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
        return OSStatus(paramErr)
      }
      return UCKeyTranslate(
        keyboardLayout,
        UInt16(truncatingIfNeeded: keyCode),
        UInt16(kUCKeyActionDisplay),
        0,
        UInt32(LMGetKbdType()),
        OptionBits(kUCKeyTranslateNoDeadKeysBit),
        &deadKeyState,
        characters.count,
        &length,
        &characters)
    }
    guard status == noErr else {
      return "?"
    }
    return String(utf16CodeUnits: characters, count: Int(length)).uppercased()
  }

  /// Glyphs for the modifiers (Cocoa or Carbon flags), in the standard order: ⌃⌥⇧⌘.
  @objc(translateModifiers:)
  static func translateModifiers(_ modifiers: UInt) -> String {
    let cocoaModifiers = NSEvent.ModifierFlags(rawValue: convertModifiersToCocoaIfNecessary(modifiers))
    return modifierPairs.filter { cocoaModifiers.contains($0.cocoa) }.map { $0.glyph }.joined()
  }

  static func translate(_ shortcut: SpectacleShortcut) -> String {
    translateModifiers(shortcut.shortcutModifiers) + translateKeyCode(shortcut.shortcutKeyCode)
  }

  static func convertCocoaModifiersToCarbon(_ modifiers: UInt) -> UInt {
    let cocoaModifiers = NSEvent.ModifierFlags(rawValue: modifiers)
    return modifierPairs.filter { cocoaModifiers.contains($0.cocoa) }.reduce(0) { $0 | $1.carbon }
  }

  static func convertCarbonModifiersToCocoa(_ modifiers: UInt) -> UInt {
    modifierPairs.filter { modifiers & $0.carbon != 0 }.reduce(0) { $0 | $1.cocoa.rawValue }
  }

  static func convertModifiersToCarbonIfNecessary(_ modifiers: UInt) -> UInt {
    SpectacleShortcut.validCocoaModifiers(modifiers) ? convertCocoaModifiersToCarbon(modifiers) : modifiers
  }

  @objc(convertModifiersToCocoaIfNecessary:)
  static func convertModifiersToCocoaIfNecessary(_ modifiers: UInt) -> UInt {
    SpectacleShortcut.validCocoaModifiers(modifiers) ? modifiers : convertCarbonModifiersToCocoa(modifiers)
  }

  private static func currentKeyboardLayoutData() -> Data? {
    for copyInputSource in [TISCopyCurrentKeyboardLayoutInputSource, TISCopyCurrentASCIICapableKeyboardLayoutInputSource] {
      guard let inputSource = copyInputSource()?.takeRetainedValue(),
        let property = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData)
      else {
        continue
      }
      return Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
    }
    return nil
  }

  private static let layoutIndependentKeyCodeTranslations: [Int: String] = [
    kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
    kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
    kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
    kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",

    kVK_ANSI_KeypadDecimal: ".",
    kVK_ANSI_KeypadMultiply: "*",
    kVK_ANSI_KeypadPlus: "+",
    kVK_ANSI_KeypadClear: "⌧",
    kVK_ANSI_KeypadDivide: "/",
    kVK_ANSI_KeypadEnter: "⌤",
    kVK_ANSI_KeypadMinus: "-",
    kVK_ANSI_KeypadEquals: "=",
    kVK_ANSI_Keypad0: "0", kVK_ANSI_Keypad1: "1", kVK_ANSI_Keypad2: "2", kVK_ANSI_Keypad3: "3",
    kVK_ANSI_Keypad4: "4", kVK_ANSI_Keypad5: "5", kVK_ANSI_Keypad6: "6", kVK_ANSI_Keypad7: "7",
    kVK_ANSI_Keypad8: "8", kVK_ANSI_Keypad9: "9",

    kVK_Return: "↩",
    kVK_Tab: "⇥",
    kVK_Space: "␣",
    kVK_Delete: "⌫",
    kVK_Escape: "⎋",
    kVK_Command: "⌘",
    kVK_Shift: "⇧",
    kVK_CapsLock: "⇪",
    kVK_Option: "⌥",
    kVK_Control: "⌃",
    kVK_RightShift: "",
    kVK_RightOption: "",
    kVK_RightControl: "",
    kVK_Function: "",
    kVK_VolumeUp: "",
    kVK_VolumeDown: "",
    kVK_Mute: "",
    kVK_Help: "",
    kVK_Home: "↖",
    kVK_PageUp: "⇞",
    kVK_ForwardDelete: "⌦",
    kVK_End: "↘",
    kVK_PageDown: "⇟",
    kVK_LeftArrow: "←",
    kVK_RightArrow: "→",
    kVK_DownArrow: "↓",
    kVK_UpArrow: "↑",
  ]
}
