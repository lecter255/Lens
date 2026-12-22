import Carbon
import Cocoa

/// Told when a shortcut recorder records a new shortcut or the user clears its shortcut.
@objc(LensShortcutRecorderDelegate)
protocol LensShortcutRecorderDelegate: NSObjectProtocol {
  @objc(shortcutRecorder:didReceiveNewShortcut:)
  func shortcutRecorder(_ shortcutRecorder: LensShortcutRecorder, didReceiveNewShortcut shortcut: LensShortcut)

  @objc(shortcutRecorder:didClearExistingShortcut:)
  func shortcutRecorder(_ shortcutRecorder: LensShortcutRecorder, didClearExistingShortcut shortcut: LensShortcut)
}

/// The pill-shaped control in the settings window that shows a shortcut and records a new one:
/// click it, then press the keys. The badge on its right clears the shortcut, or while recording
/// stops recording.
@objc(LensShortcutRecorder)
final class LensShortcutRecorder: NSView {
  private static let trackingAreaOptions: NSTrackingArea.Options = [
    .mouseEnteredAndExited, .activeWhenFirstResponder, .enabledDuringMouseDrag,
  ]

  private static let cocoaModifierFlagsMask: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

  /// F1 through F20, which make a shortcut without any modifier.
  static let functionKeyCodes: Set<Int> = [
    kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
    kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
  ]

  @objc var shortcutName: String?
  @objc var shortcutValidation: LensShortcutValidation?
  @objc weak var delegate: LensShortcutRecorderDelegate?

  @objc var shortcut: LensShortcut? {
    didSet {
      updateTrackingArea()
      needsDisplay = true
    }
  }

  private(set) var isRecording = false
  private var isMouseDown = false
  private var isMouseAboveBadge = false
  private var badgeButtonTrackingArea: NSTrackingArea?
  private var symbolicHotKeyMode: UnsafeMutableRawPointer?

  /// Turn system shortcuts (such as Mission Control's) off and back on. Replaced in tests.
  var disableSystemShortcuts: () -> UnsafeMutableRawPointer? = {
    PushSymbolicHotKeyMode(OptionBits(kHIHotKeyModeAllDisabled))
  }
  var restoreSystemShortcuts: (UnsafeMutableRawPointer) -> Void = { PopSymbolicHotKeyMode($0) }

  @objc override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    updateTrackingArea()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    updateTrackingArea()
  }

  /// Whether a key with these Cocoa modifiers can be recorded as a shortcut.
  static func canRecord(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
    functionKeyCodes.contains(keyCode) || LensShortcut.validCocoaModifiers(modifiers.rawValue)
  }

  // MARK: - Responder

  override var acceptsFirstResponder: Bool { true }

  override func resignFirstResponder() -> Bool {
    stopRecording()
    return true
  }

  // Closing the window or moving to another card doesn't make the recorder resign first responder, so
  // also stop when it leaves its window or the window stops being the key window.
  override func viewWillMove(toWindow newWindow: NSWindow?) {
    super.viewWillMove(toWindow: newWindow)
    stopRecording()
    let notificationCenter = NotificationCenter.default
    notificationCenter.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
    if let newWindow = newWindow {
      notificationCenter.addObserver(
        self, selector: #selector(windowDidResignKey), name: NSWindow.didResignKeyNotification, object: newWindow)
    }
  }

  @objc private func windowDidResignKey() {
    stopRecording()
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    isMouseDown = true
    needsDisplay = true
  }

  override func mouseUp(with event: NSEvent) {
    let locationInView = convert(event.locationInWindow, from: nil)
    if badgeButtonTrackingArea != nil && isMousePoint(locationInView, in: Self.badgeRect(inBounds: bounds)) {
      if isRecording {
        stopRecording()
      } else {
        clearShortcut()
      }
    } else if isMousePoint(locationInView, in: bounds) {
      startRecording()
    } else {
      needsDisplay = true
    }
    isMouseDown = false
  }

  override func mouseEntered(with event: NSEvent) {
    isMouseAboveBadge = event.trackingArea == badgeButtonTrackingArea
    needsDisplay = true
  }

  override func mouseExited(with event: NSEvent) {
    isMouseAboveBadge = event.trackingArea != badgeButtonTrackingArea
    needsDisplay = true
  }

  override func keyDown(with event: NSEvent) {
    if !performKeyEquivalent(with: event) {
      super.keyDown(with: event)
    }
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    guard window?.firstResponder === self else {
      return false
    }
    let modifierFlags = event.modifierFlags.intersection(Self.cocoaModifierFlagsMask)
    let keyCode = Int(event.keyCode)
    if keyCode == kVK_Escape && modifierFlags.isEmpty {
      stopRecording()
      return true
    }
    guard isRecording && Self.canRecord(keyCode: keyCode, modifiers: modifierFlags) else {
      return false
    }
    let newShortcut = LensShortcut(
      shortcutName: shortcutName, shortcutKeyCode: keyCode, shortcutModifiers: modifierFlags.rawValue)
    do {
      try shortcutValidation?.validate(newShortcut)
      shortcut = newShortcut
      delegate?.shortcutRecorder(self, didReceiveNewShortcut: newShortcut)
    } catch {
      NSAlert(error: error).runModal()
    }
    stopRecording()
    return true
  }

  override func flagsChanged(with event: NSEvent) {
    if isRecording {
      needsDisplay = true
    }
  }

  // MARK: - Recording

  func startRecording() {
    // A second click while recording must not turn system shortcuts off twice: only one of the two
    // would be undone, leaving them off.
    guard !isRecording else {
      return
    }
    isRecording = true
    // Turn off system shortcuts so that they can be recorded.
    symbolicHotKeyMode = disableSystemShortcuts()
    updateTrackingArea()
    needsDisplay = true
  }

  func stopRecording() {
    guard isRecording else {
      return
    }
    if let symbolicHotKeyMode = symbolicHotKeyMode {
      restoreSystemShortcuts(symbolicHotKeyMode)
    }
    symbolicHotKeyMode = nil
    isRecording = false
    isMouseAboveBadge = false
    updateTrackingArea()
    needsDisplay = true
  }

  private func clearShortcut() {
    guard let clearedShortcut = shortcut else {
      return
    }
    delegate?.shortcutRecorder(self, didClearExistingShortcut: clearedShortcut)
    isMouseAboveBadge = false
    shortcut = nil
  }

  private func updateTrackingArea() {
    if let badgeButtonTrackingArea = badgeButtonTrackingArea {
      removeTrackingArea(badgeButtonTrackingArea)
      self.badgeButtonTrackingArea = nil
    }
    if isRecording || shortcut != nil {
      let trackingArea = NSTrackingArea(
        rect: Self.badgeRect(inBounds: bounds), options: Self.trackingAreaOptions, owner: self, userInfo: nil)
      addTrackingArea(trackingArea)
      badgeButtonTrackingArea = trackingArea
    }
  }

  // MARK: - Drawing

  override func draw(_ dirtyRect: NSRect) {
    let rect = bounds
    let radius = rect.height / 2
    drawBorder(in: rect, radius: radius)
    drawBackground(in: rect, radius: radius)
    drawBadge(in: rect)
    drawLabel(in: rect)
  }

  private func drawBorder(in rect: NSRect, radius: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()
    NSColor.separatorColor.set()
    rect.fill()
    NSGraphicsContext.restoreGraphicsState()
  }

  private func drawBackground(in rect: NSRect, radius: CGFloat) {
    let startingColor: NSColor
    let endingColor: NSColor
    if isRecording {
      startingColor = NSColor(deviceRed: 0.784, green: 0.953, blue: 1.0, alpha: 1.0)
      endingColor = NSColor(deviceRed: 0.694, green: 0.859, blue: 1.0, alpha: 1.0)
    } else {
      startingColor = (NSColor.white.shadow(withLevel: 0.2) ?? .white).withAlphaComponent(0.9)
      endingColor = (NSColor.white.highlight(withLevel: 0.2) ?? .white).withAlphaComponent(0.9)
    }
    let isPressed = !isRecording && isMouseDown && !isMouseAboveBadge
    let gradient = isPressed
      ? NSGradient(starting: endingColor, ending: startingColor)
      : NSGradient(starting: startingColor, ending: endingColor)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: radius, yRadius: radius).addClip()
    gradient?.draw(in: rect, angle: 90)
    NSGraphicsContext.restoreGraphicsState()
  }

  private func drawBadge(in rect: NSRect) {
    let badgeRect = Self.badgeRect(inBounds: rect)
    if isRecording != (shortcut != nil) {
      drawCancelOrClearBadge(in: badgeRect, opacity: isMouseAboveBadge && isMouseDown ? 0.5 : 0.25)
    } else if isRecording {
      drawRevertBadge(in: badgeRect)
    }
  }

  private func drawCancelOrClearBadge(in rect: NSRect, opacity: CGFloat) {
    let scale = CGSize(width: rect.width / 13, height: rect.height / 13)
    NSGraphicsContext.saveGraphicsState()
    NSColor(calibratedWhite: 0, alpha: opacity).setFill()
    NSBezierPath(ovalIn: rect).fill()
    NSColor.white.setStroke()
    let cross = NSBezierPath()
    cross.lineWidth = scale.width * 1.4
    cross.move(to: Self.point(4, 4, in: rect, scale: scale))
    cross.line(to: Self.point(9, 9, in: rect, scale: scale))
    cross.move(to: Self.point(9, 4, in: rect, scale: scale))
    cross.line(to: Self.point(4, 9, in: rect, scale: scale))
    cross.stroke()
    NSGraphicsContext.restoreGraphicsState()
  }

  private func drawRevertBadge(in rect: NSRect) {
    let scale = rect.size
    func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { Self.point(x, y, in: rect, scale: scale) }
    NSGraphicsContext.saveGraphicsState()
    let swoosh = NSBezierPath()
    swoosh.lineWidth = scale.width
    swoosh.move(to: p(0.0489685, 0.6181513))
    swoosh.line(to: p(0.4085750, 0.9469318))
    swoosh.line(to: p(0.4085750, 0.7226146))
    swoosh.curve(
      to: p(0.8508247, 0.4836237), controlPoint1: p(0.4085750, 0.7226146), controlPoint2: p(0.8371143, 0.7491841))
    swoosh.curve(
      to: p(0.5507195, 0.0530682), controlPoint1: p(0.8677834, 0.1545071), controlPoint2: p(0.5507195, 0.0530682))
    swoosh.curve(
      to: p(0.7421721, 0.3391942), controlPoint1: p(0.5507195, 0.0530682), controlPoint2: p(0.7458685, 0.1913146))
    swoosh.curve(
      to: p(0.4085750, 0.5154130), controlPoint1: p(0.7383412, 0.4930328), controlPoint2: p(0.4085750, 0.5154130))
    swoosh.line(to: p(0.4085750, 0.2654000))
    swoosh.fill()
    NSGraphicsContext.restoreGraphicsState()
  }

  private func drawLabel(in rect: NSRect) {
    var label: String
    if isRecording && !isMouseAboveBadge {
      label = NSLocalizedString(
        "ShortcutRecorderLabelEnterShortcut",
        comment: "The shortcut recorder label displayed when the shorcut recorder is recording a shortcut")
    } else if isRecording && shortcut == nil {
      label = NSLocalizedString(
        "ShortcutRecorderLabelStopRecording",
        comment: "The shortcut recorder label displayed when the shorcut recorder is recording a shortcut and the shortcut recorder does not have a previously recorded shortcut")
    } else if isRecording {
      label = NSLocalizedString(
        "ShortcutRecorderLabelUseExisting",
        comment: "The shortcut recorder label displayed when the shorcut recorder is recording a shortcut and the shortcut recorder does have a previously recorded shortcut")
    } else if let shortcut = shortcut {
      label = shortcut.displayString()
    } else {
      label = NSLocalizedString(
        "ShortcutRecorderLabelClickToRecord",
        comment: "The shortcut recorder label displayed when the shorcut recorder is cleared and ready to record a new shortcut")
    }
    let heldModifiers = NSEvent.modifierFlags.intersection(Self.cocoaModifierFlagsMask)
    if isRecording && !heldModifiers.isEmpty {
      label = LensShortcutTranslations.translateModifiers(heldModifiers.rawValue)
    }
    drawString(label, in: rect)
  }

  private func drawString(_ string: String, in rect: NSRect) {
    let paragraphStyle = NSMutableParagraphStyle()
    paragraphStyle.lineBreakMode = .byTruncatingTail
    paragraphStyle.alignment = .center
    let textShadow = NSShadow()
    textShadow.shadowColor = .white
    textShadow.shadowOffset = NSSize(width: 0, height: -1)
    textShadow.shadowBlurRadius = 0
    let attributes: [NSAttributedString.Key: Any] = [
      .paragraphStyle: paragraphStyle,
      .shadow: textShadow,
      .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
      .foregroundColor: NSColor.black,
    ]
    var labelRect = rect
    labelRect.origin.y = -(rect.midY - (string as NSString).size(withAttributes: attributes).height / 2)
    (string as NSString).draw(in: labelRect, withAttributes: attributes)
  }

  static func badgeRect(inBounds bounds: NSRect) -> NSRect {
    let size = NSSize(width: 13, height: 13)
    return NSRect(
      origin: NSPoint(x: bounds.maxX - size.width - 4, y: ((bounds.maxY - size.height) / 2).rounded(.down)),
      size: size)
  }

  private static func point(_ x: CGFloat, _ y: CGFloat, in rect: NSRect, scale: CGSize) -> NSPoint {
    NSPoint(x: x * scale.width + rect.origin.x, y: y * scale.height + rect.origin.y)
  }
}
