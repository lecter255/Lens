import AppKit
import ApplicationServices

/// A window or application seen through the Accessibility API, which is how Lens reads and sets
/// other apps' window frames. Frames are in accessibility coordinates: the origin is the top left of
/// the primary screen (the one with the menu bar) and y grows downward.
///
/// Not final so the specs can replace it with a fake.
@objc(SpectacleAccessibilityElement)
class SpectacleAccessibilityElement: NSObject {
  private let underlyingElement: AXUIElement?

  init(underlyingElement: AXUIElement?) {
    self.underlyingElement = underlyingElement
    super.init()
  }

  /// An element with nothing behind it. Only useful for test doubles.
  override convenience init() {
    self.init(underlyingElement: nil)
  }

  @objc static func frontmostApplicationElement() -> SpectacleAccessibilityElement? {
    guard let frontmostApplication = NSWorkspace.shared.frontmostApplication else {
      return nil
    }
    return SpectacleAccessibilityElement(
      underlyingElement: AXUIElementCreateApplication(frontmostApplication.processIdentifier))
  }

  @objc static func frontmostWindowElement() -> SpectacleAccessibilityElement? {
    guard let frontmostApplicationElement = frontmostApplicationElement() else {
      NSLog("Failed to find the application that currently has focus.")
      return nil
    }
    guard let frontmostWindowElement = frontmostApplicationElement.element(withAttribute: kAXFocusedWindowAttribute) else {
      NSLog("Invalid accessibility element provided, unable to determine the size and position of the window.")
      return nil
    }
    return frontmostWindowElement
  }

  func element(withAttribute attribute: String) -> SpectacleAccessibilityElement? {
    guard let value = copyValue(ofAttribute: attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
      return nil
    }
    return SpectacleAccessibilityElement(underlyingElement: (value as! AXUIElement))
  }

  func stringValue(ofAttribute attribute: String) -> String? {
    guard let value = copyValue(ofAttribute: attribute), CFGetTypeID(value) == CFStringGetTypeID() else {
      return nil
    }
    return (value as! CFString) as String
  }

  /// The element's frame, or `CGRect.null` if it can't be read.
  @objc func rectOfElement() -> CGRect {
    var position = CGPoint.zero
    var size = CGSize.zero
    guard axValue(ofAttribute: kAXPositionAttribute, type: .cgPoint, into: &position),
      axValue(ofAttribute: kAXSizeAttribute, type: .cgSize, into: &size)
    else {
      return .null
    }
    return CGRect(origin: position, size: size)
  }

  /// Sets the element's frame. The size is set before and after the position: some apps clamp a
  /// window's size to the screen it's on, so the second pass applies the size on the new screen.
  @objc func setRectOfElement(_ rect: CGRect) {
    var origin = rect.origin
    var size = rect.size
    guard let positionValue = AXValueCreate(.cgPoint, &origin), let sizeValue = AXValueCreate(.cgSize, &size) else {
      return
    }
    // Chrome, Electron apps and anything VoiceOver has touched turn on AXEnhancedUserInterface, which
    // animates frame changes and can leave the window at the wrong size. Turn it off while moving.
    let applicationElement = owningApplicationElement()
    let enhancedUserInterface = "AXEnhancedUserInterface" as CFString
    var wasEnhanced = false
    if let applicationElement = applicationElement {
      var value: CFTypeRef?
      if AXUIElementCopyAttributeValue(applicationElement, enhancedUserInterface, &value) == .success,
        let flag = value as? Bool, flag
      {
        wasEnhanced = true
        AXUIElementSetAttributeValue(applicationElement, enhancedUserInterface, kCFBooleanFalse)
      }
    }
    setValue(sizeValue, forAttribute: kAXSizeAttribute)
    setValue(positionValue, forAttribute: kAXPositionAttribute)
    setValue(sizeValue, forAttribute: kAXSizeAttribute)
    if wasEnhanced, let applicationElement = applicationElement {
      AXUIElementSetAttributeValue(applicationElement, enhancedUserInterface, kCFBooleanTrue)
    }
  }

  /// The application that owns this element, or nil for an element with nothing behind it.
  private func owningApplicationElement() -> AXUIElement? {
    guard let underlyingElement = underlyingElement else {
      return nil
    }
    var pid: pid_t = 0
    guard AXUIElementGetPid(underlyingElement, &pid) == .success, pid > 0 else {
      return nil
    }
    return AXUIElementCreateApplication(pid)
  }

  /// Flips `rect` between AppKit's bottom-left-origin coordinates and accessibility's top-left-origin
  /// coordinates. The conversion is its own inverse.
  @objc(normalizeCoordinatesOfRect:frameOfScreen:)
  static func normalizeCoordinates(of rect: CGRect, frameOfScreen: CGRect) -> CGRect {
    let frameOfScreenWithMenuBar = NSScreen.screens.first?.frame ?? .zero
    var rect = rect
    rect.origin.y =
      frameOfScreen.size.height - rect.maxY + (frameOfScreenWithMenuBar.size.height - frameOfScreen.size.height)
    return rect
  }

  /// Brings the window to the front of its app and makes it the app's main window.
  func raise() {
    guard let underlyingElement = underlyingElement else {
      return
    }
    AXUIElementSetAttributeValue(underlyingElement, kAXMainAttribute as CFString, kCFBooleanTrue)
    AXUIElementPerformAction(underlyingElement, kAXRaiseAction as CFString)
  }

  @objc func isSheet() -> Bool {
    stringValue(ofAttribute: kAXRoleAttribute) == kAXSheetRole
  }

  @objc func isSystemDialog() -> Bool {
    stringValue(ofAttribute: kAXSubroleAttribute) == kAXSystemDialogSubrole
  }

  private func copyValue(ofAttribute attribute: String) -> CFTypeRef? {
    guard let underlyingElement = underlyingElement else {
      return nil
    }
    var value: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(underlyingElement, attribute as CFString, &value)
    guard result == .success, let copiedValue = value else {
      NSLog("Unable to get the accessibility attribute %@ (error code %d)", attribute, result.rawValue)
      return nil
    }
    return copiedValue
  }

  private func axValue<T>(ofAttribute attribute: String, type: AXValueType, into result: inout T) -> Bool {
    guard let value = copyValue(ofAttribute: attribute), CFGetTypeID(value) == AXValueGetTypeID() else {
      return false
    }
    let axValue = value as! AXValue
    return AXValueGetType(axValue) == type && AXValueGetValue(axValue, type, &result)
  }

  private func setValue(_ value: AXValue, forAttribute attribute: String) {
    guard let underlyingElement = underlyingElement else {
      return
    }
    let result = AXUIElementSetAttributeValue(underlyingElement, attribute as CFString, value)
    if result != .success {
      NSLog("Unable to set the accessibility attribute %@ (error code %d)", attribute, result.rawValue)
    }
  }
}
