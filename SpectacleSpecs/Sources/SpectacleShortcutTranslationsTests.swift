import AppKit
import Carbon
import XCTest

@testable import Spectacle

private func shortcut(forKeyBinding keyBinding: String?) -> SpectacleShortcut {
  SpectacleShortcut(shortcutName: nil, shortcutKeyBinding: keyBinding)
}

final class SpectacleShortcutTranslationsTests: XCTestCase {
  func testTranslateAlphanumericKeyCodes() {
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_A), "A")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_B), "B")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_C), "C")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_D), "D")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_E), "E")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_F), "F")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_G), "G")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_H), "H")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_I), "I")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_J), "J")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_K), "K")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_L), "L")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_M), "M")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_N), "N")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_O), "O")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_P), "P")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Q), "Q")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_R), "R")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_S), "S")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_T), "T")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_U), "U")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_V), "V")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_W), "W")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_X), "X")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Y), "Y")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Z), "Z")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_0), "0")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_1), "1")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_2), "2")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_3), "3")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_4), "4")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_5), "5")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_6), "6")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_7), "7")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_8), "8")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_9), "9")
  }

  func testTranslateKeyboardLayoutIndependentKeyCodes() {
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F1), "F1")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F2), "F2")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F3), "F3")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F4), "F4")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F5), "F5")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F6), "F6")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F7), "F7")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F8), "F8")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F9), "F9")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F10), "F10")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F11), "F11")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F12), "F12")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F13), "F13")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F14), "F14")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F15), "F15")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F16), "F16")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F17), "F17")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F18), "F18")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F19), "F19")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_F20), "F20")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadDecimal), ".")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadMultiply), "*")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadPlus), "+")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadClear), "⌧")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadDivide), "/")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadEnter), "⌤")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadMinus), "-")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadEquals), "=")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad0), "0")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad1), "1")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad2), "2")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad3), "3")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad4), "4")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad5), "5")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad6), "6")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad7), "7")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad8), "8")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad9), "9")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Return), "↩")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Tab), "⇥")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Space), "␣")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Delete), "⌫")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Escape), "⎋")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Command), "⌘")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Shift), "⇧")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_CapsLock), "⇪")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Option), "⌥")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Control), "⌃")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_RightShift), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_RightOption), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_RightControl), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Function), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_VolumeUp), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_VolumeDown), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Mute), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Help), "")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_Home), "↖")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_PageUp), "⇞")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_ForwardDelete), "⌦")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_End), "↘")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_PageDown), "⇟")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_LeftArrow), "←")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_RightArrow), "→")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_DownArrow), "↓")
    XCTAssertEqual(SpectacleShortcutTranslations.translateKeyCode(kVK_UpArrow), "↑")
  }

  func testTranslateEmptyModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.translateModifiers(0), "")
  }

  func testTranslateModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.control.rawValue), "⌃")
    XCTAssertEqual(SpectacleShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.option.rawValue), "⌥")
    XCTAssertEqual(SpectacleShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.shift.rawValue), "⇧")
    XCTAssertEqual(SpectacleShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.command.rawValue), "⌘")
  }

  func testTranslateShortcuts() {
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+c")), "⌥⌘C")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+f")), "⌥⌘F")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+left")), "⌥⌘←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+right")), "⌥⌘→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+up")), "⌥⌘↑")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+down")), "⌥⌘↓")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+command+left")), "⌃⌘←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+shift+command+left")), "⌃⇧⌘←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+command+right")), "⌃⌘→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+shift+command+right")), "⌃⇧⌘→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+command+right")), "⌃⌥⌘→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+command+left")), "⌃⌥⌘←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+right")), "⌃⌥→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+left")), "⌃⌥←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+shift+right")), "⌃⌥⇧→")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+shift+left")), "⌃⌥⇧←")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+z")), "⌥⌘Z")
    XCTAssertEqual(SpectacleShortcutTranslations.translate(shortcut(forKeyBinding: "option+shift+command+z")), "⌥⇧⌘Z")
  }

  func testConvertEmptyModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(0), 0)
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(0), 0)
  }

  func testConvertInvalidModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(42), 0)
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(42), 0)
  }

  func testConvertCocoaModifiersToCarbonModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.control.rawValue), UInt(controlKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.option.rawValue), UInt(optionKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.shift.rawValue), UInt(shiftKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.command.rawValue), UInt(cmdKey))
  }

  func testConvertCarbonModifiersToCocoaModifiers() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(UInt(controlKey)), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(UInt(optionKey)), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(UInt(shiftKey)), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertCarbonModifiersToCocoa(UInt(cmdKey)), NSEvent.ModifierFlags.command.rawValue)
  }

  func testConvertModifiersToCarbonModifiersIfNecessary() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(controlKey)), UInt(controlKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(optionKey)), UInt(optionKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(shiftKey)), UInt(shiftKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(cmdKey)), UInt(cmdKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.control.rawValue), UInt(controlKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.option.rawValue), UInt(optionKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.shift.rawValue), UInt(shiftKey))
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.command.rawValue), UInt(cmdKey))
  }

  func testConvertModifiersToCocoaModifiersIfNecessary() {
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.control.rawValue), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.option.rawValue), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.shift.rawValue), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.command.rawValue), NSEvent.ModifierFlags.command.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(controlKey)), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(optionKey)), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(shiftKey)), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(cmdKey)), NSEvent.ModifierFlags.command.rawValue)
  }
}
