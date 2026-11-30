import AppKit
import Carbon
import XCTest

@testable import Lens

private func shortcut(forKeyBinding keyBinding: String?) -> LensShortcut {
  LensShortcut(shortcutName: nil, shortcutKeyBinding: keyBinding)
}

final class LensShortcutTranslationsTests: XCTestCase {
  func testTranslateAlphanumericKeyCodes() {
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_A), "A")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_B), "B")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_C), "C")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_D), "D")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_E), "E")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_F), "F")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_G), "G")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_H), "H")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_I), "I")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_J), "J")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_K), "K")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_L), "L")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_M), "M")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_N), "N")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_O), "O")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_P), "P")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Q), "Q")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_R), "R")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_S), "S")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_T), "T")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_U), "U")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_V), "V")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_W), "W")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_X), "X")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Y), "Y")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Z), "Z")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_0), "0")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_1), "1")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_2), "2")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_3), "3")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_4), "4")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_5), "5")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_6), "6")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_7), "7")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_8), "8")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_9), "9")
  }

  func testTranslateKeyboardLayoutIndependentKeyCodes() {
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F1), "F1")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F2), "F2")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F3), "F3")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F4), "F4")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F5), "F5")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F6), "F6")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F7), "F7")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F8), "F8")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F9), "F9")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F10), "F10")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F11), "F11")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F12), "F12")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F13), "F13")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F14), "F14")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F15), "F15")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F16), "F16")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F17), "F17")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F18), "F18")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F19), "F19")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_F20), "F20")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadDecimal), ".")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadMultiply), "*")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadPlus), "+")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadClear), "⌧")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadDivide), "/")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadEnter), "⌤")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadMinus), "-")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_KeypadEquals), "=")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad0), "0")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad1), "1")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad2), "2")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad3), "3")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad4), "4")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad5), "5")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad6), "6")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad7), "7")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad8), "8")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ANSI_Keypad9), "9")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Return), "↩")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Tab), "⇥")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Space), "␣")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Delete), "⌫")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Escape), "⎋")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Command), "⌘")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Shift), "⇧")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_CapsLock), "⇪")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Option), "⌥")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Control), "⌃")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_RightShift), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_RightOption), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_RightControl), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Function), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_VolumeUp), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_VolumeDown), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Mute), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Help), "")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_Home), "↖")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_PageUp), "⇞")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_ForwardDelete), "⌦")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_End), "↘")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_PageDown), "⇟")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_LeftArrow), "←")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_RightArrow), "→")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_DownArrow), "↓")
    XCTAssertEqual(LensShortcutTranslations.translateKeyCode(kVK_UpArrow), "↑")
  }

  func testTranslateEmptyModifiers() {
    XCTAssertEqual(LensShortcutTranslations.translateModifiers(0), "")
  }

  func testTranslateModifiers() {
    XCTAssertEqual(LensShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.control.rawValue), "⌃")
    XCTAssertEqual(LensShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.option.rawValue), "⌥")
    XCTAssertEqual(LensShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.shift.rawValue), "⇧")
    XCTAssertEqual(LensShortcutTranslations.translateModifiers(NSEvent.ModifierFlags.command.rawValue), "⌘")
  }

  func testTranslateShortcuts() {
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+c")), "⌥⌘C")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+f")), "⌥⌘F")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+left")), "⌥⌘←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+right")), "⌥⌘→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+up")), "⌥⌘↑")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+down")), "⌥⌘↓")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+command+left")), "⌃⌘←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+shift+command+left")), "⌃⇧⌘←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+command+right")), "⌃⌘→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+shift+command+right")), "⌃⇧⌘→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+command+right")), "⌃⌥⌘→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+command+left")), "⌃⌥⌘←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+right")), "⌃⌥→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+left")), "⌃⌥←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+shift+right")), "⌃⌥⇧→")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "control+option+shift+left")), "⌃⌥⇧←")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+command+z")), "⌥⌘Z")
    XCTAssertEqual(LensShortcutTranslations.translate(shortcut(forKeyBinding: "option+shift+command+z")), "⌥⇧⌘Z")
  }

  func testConvertEmptyModifiers() {
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(0), 0)
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(0), 0)
  }

  func testConvertInvalidModifiers() {
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(42), 0)
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(42), 0)
  }

  func testConvertCocoaModifiersToCarbonModifiers() {
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.control.rawValue), UInt(controlKey))
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.option.rawValue), UInt(optionKey))
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.shift.rawValue), UInt(shiftKey))
    XCTAssertEqual(LensShortcutTranslations.convertCocoaModifiersToCarbon(NSEvent.ModifierFlags.command.rawValue), UInt(cmdKey))
  }

  func testConvertCarbonModifiersToCocoaModifiers() {
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(UInt(controlKey)), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(UInt(optionKey)), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(UInt(shiftKey)), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertCarbonModifiersToCocoa(UInt(cmdKey)), NSEvent.ModifierFlags.command.rawValue)
  }

  func testConvertModifiersToCarbonModifiersIfNecessary() {
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(controlKey)), UInt(controlKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(optionKey)), UInt(optionKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(shiftKey)), UInt(shiftKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(UInt(cmdKey)), UInt(cmdKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.control.rawValue), UInt(controlKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.option.rawValue), UInt(optionKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.shift.rawValue), UInt(shiftKey))
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCarbonIfNecessary(NSEvent.ModifierFlags.command.rawValue), UInt(cmdKey))
  }

  func testConvertModifiersToCocoaModifiersIfNecessary() {
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.control.rawValue), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.option.rawValue), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.shift.rawValue), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(NSEvent.ModifierFlags.command.rawValue), NSEvent.ModifierFlags.command.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(controlKey)), NSEvent.ModifierFlags.control.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(optionKey)), NSEvent.ModifierFlags.option.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(shiftKey)), NSEvent.ModifierFlags.shift.rawValue)
    XCTAssertEqual(LensShortcutTranslations.convertModifiersToCocoaIfNecessary(UInt(cmdKey)), NSEvent.ModifierFlags.command.rawValue)
  }
}
