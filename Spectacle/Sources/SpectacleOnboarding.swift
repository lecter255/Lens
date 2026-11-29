import AppKit
import SwiftUI

/// What the first-run tour needs from the app delegate.
@objc(SpectacleOnboardingDelegate)
public protocol SpectacleOnboardingDelegate: AnyObject {
  /// The shortcut's display string, such as "⌥⌘←", or nil if it has none.
  @objc(onboardingShortcutDisplayStringForShortcutName:)
  func onboardingShortcutDisplayString(forShortcutName shortcutName: String) -> String?
  /// The stored name of the shortcut `event` presses, or nil. Spectacle's own shortcuts are off
  /// while it is frontmost, so the tour watches for them itself.
  @objc(onboardingShortcutNameMatchingEvent:)
  func onboardingShortcutName(matching event: NSEvent) -> String?
  /// Performs a shortcut on the frontmost window, which is the tour's own window.
  @objc(onboardingPerformShortcutNamed:)
  func onboardingPerformShortcut(named shortcutName: String)
  @objc(onboardingOpenAccessibilitySettings)
  func onboardingOpenAccessibilitySettings()
  @objc(onboardingShowSettings)
  func onboardingShowSettings()
}

/// The first-run tour: asks for Accessibility access if needed, then has people try a half, a
/// corner and Fill Screen on the tour's own window.
@objc(SpectacleOnboardingWindowController)
public final class SpectacleOnboardingWindowController: NSObject, NSWindowDelegate {
  /// Set once the tour has been finished or skipped, so it shows only on first launch.
  @objc public static let completedDefaultsKey = "SpectacleOnboardingCompleted"
  /// Posted by the settings window's "Show Welcome Tour" button.
  @objc public static let showNotificationName = "SpectacleShowOnboardingNotification"
  /// Posted by the app whenever one of its global shortcuts moves a window, with the shortcut's
  /// name under `shortcutNameUserInfoKey`. If the global shortcuts are live while the tour is in
  /// front, they take the key press before the tour sees it, so the tour listens for this too.
  @objc public static let shortcutPerformedNotificationName = "SpectacleShortcutPerformedNotification"
  @objc public static let shortcutNameUserInfoKey = "SpectacleShortcutName"

  @objc public static var isCompleted: Bool {
    UserDefaults.standard.bool(forKey: completedDefaultsKey)
  }

  @objc public weak var delegate: SpectacleOnboardingDelegate? {
    didSet { model.delegate = delegate }
  }

  private let model = OnboardingModel()
  private var window: NSWindow?
  private var keyMonitor: Any?
  private var performedObserver: NSObjectProtocol?

  @objc public func show() {
    let window = self.window ?? makeWindow()
    model.start()
    window.center()
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    startWatchingKeys()
  }

  public func windowWillClose(_ notification: Notification) {
    finish()
  }

  private func finish() {
    UserDefaults.standard.set(true, forKey: Self.completedDefaultsKey)
    model.stop()
    if let keyMonitor = keyMonitor {
      NSEvent.removeMonitor(keyMonitor)
      self.keyMonitor = nil
    }
    if let performedObserver = performedObserver {
      NotificationCenter.default.removeObserver(performedObserver)
      self.performedObserver = nil
    }
  }

  private func close() {
    finish()
    window?.orderOut(nil)
  }

  private func startWatchingKeys() {
    guard keyMonitor == nil else {
      return
    }
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self = self, event.window === self.window,
        let shortcutName = self.model.delegate?.onboardingShortcutName(matching: event)
      else {
        return event
      }
      self.model.didPress(shortcutName)
      return nil
    }
    performedObserver = NotificationCenter.default.addObserver(
      forName: Notification.Name(Self.shortcutPerformedNotificationName), object: nil, queue: .main
    ) { [weak self] notification in
      guard let self = self, self.window?.isKeyWindow == true,
        let shortcutName = notification.userInfo?[Self.shortcutNameUserInfoKey] as? String
      else {
        return
      }
      self.model.didObserve(shortcutName)
    }
  }

  private func makeWindow() -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 640, height: 580),
      styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: true
    )
    window.titlebarAppearsTransparent = true
    window.title = "Welcome to \(appDisplayName)"
    window.isReleasedWhenClosed = false
    window.minSize = NSSize(width: 460, height: 420)
    window.delegate = self
    model.onClose = { [weak self] in self?.close() }
    window.contentView = NSHostingView(rootView: OnboardingView(model: model))
    self.window = window
    return window
  }
}

/// One "try it" step of the tour.
struct OnboardingLesson: Equatable {
  /// The shortcuts shown, one row each. Pressing any of them completes the lesson.
  var shortcutNames: [String]
  /// A label for each row, such as "Top right". Empty when the lesson shows one shortcut.
  var rowLabels: [String] = []
  /// Other shortcuts that also complete the lesson without being shown, such as the left corners.
  var alsoAccepted: [String] = []
  var heading: String
  var detail: String
  var nextTitle: String
  /// Shows a tip about Undo, with its shortcut, under the keys.
  var showsUndoTip = false

  func accepts(_ shortcutName: String) -> Bool {
    shortcutNames.contains(shortcutName) || alsoAccepted.contains(shortcutName)
  }
}

final class OnboardingModel: ObservableObject {
  enum Step: Equatable {
    case keyboard
    case permission
    case lesson(Int)
    case done
  }

  static let lessons = [
    OnboardingLesson(
      shortcutNames: ["MoveToLeftHalf"],
      heading: "Snap this window to the left",
      detail: "Then keep the keys held and press the opposite arrow to grow it, or the same arrow to shrink it.",
      nextTitle: "Next: corners"),
    OnboardingLesson(
      shortcutNames: ["MoveToUpperRight", "MoveToLowerRight"],
      rowLabels: ["Top right", "Bottom right"],
      alsoAccepted: ["MoveToUpperLeft", "MoveToLowerLeft"],
      heading: "Now try a corner",
      detail: "Top corners use the arrow keys. Add Shift for the bottom corners. Use ← instead of → for the left side.",
      nextTitle: "Next: fill the screen"),
    OnboardingLesson(
      shortcutNames: ["MoveToFullscreen"],
      heading: "Fill the screen",
      detail: "The window grows to cover the whole screen, without switching to full-screen mode.",
      nextTitle: "Finish",
      showsUndoTip: true),
  ]

  weak var delegate: SpectacleOnboardingDelegate?
  var onClose: () -> Void = {}

  @Published var step: Step = .keyboard
  @Published var keyboardStyle = KeyboardStyle.current
  @Published var justGranted = false
  @Published var completedLessons: Set<Int> = []
  @Published var shortcuts: [String: String] = [:]

  private let permission = SpectacleAccessibilityPermission()

  func start() {
    completedLessons = []
    justGranted = false
    var strings: [String: String] = [:]
    for lesson in Self.lessons {
      for name in lesson.shortcutNames {
        strings[name] = delegate?.onboardingShortcutDisplayString(forShortcutName: name)
      }
    }
    strings["UndoLastMove"] = delegate?.onboardingShortcutDisplayString(forShortcutName: "UndoLastMove")
    shortcuts = strings
    keyboardStyle = KeyboardStyle.current
    step = .keyboard
  }

  /// Saves the keyboard picked on the first step and moves on.
  func choose(_ style: KeyboardStyle) {
    KeyboardStyle.current = style
    keyboardStyle = style
    NotificationCenter.default.post(name: Notification.Name(KeyboardStyle.changedNotificationName), object: nil)
    if SpectacleAccessibilityPermission.isGranted {
      step = .lesson(0)
    } else {
      step = .permission
      permission.waitUntilGranted(checkingEvery: 1) { [weak self] in
        self?.justGranted = true
        self?.step = .lesson(0)
      }
    }
  }

  func stop() {
    permission.stopWaiting()
  }

  /// The tour caught the key press itself, so it moves the window too.
  func didPress(_ shortcutName: String) {
    delegate?.onboardingPerformShortcut(named: shortcutName)
    didObserve(shortcutName)
  }

  /// A shortcut was used, and the window has already moved.
  func didObserve(_ shortcutName: String) {
    if case .lesson(let index) = step, Self.lessons[index].accepts(shortcutName) {
      completedLessons.insert(index)
    }
  }

  func next() {
    switch step {
    case .keyboard:
      choose(keyboardStyle)
    case .permission:
      step = .lesson(0)
    case .lesson(let index):
      justGranted = false
      step = index + 1 < Self.lessons.count ? .lesson(index + 1) : .done
    case .done:
      onClose()
    }
  }

  var progress: Double {
    switch step {
    case .keyboard, .permission: return 0
    case .lesson(let index): return Double(index + (completedLessons.contains(index) ? 1 : 0)) / Double(Self.lessons.count)
    case .done: return 1
    }
  }
}

private let successGreen = adaptiveColor(light: 0x1E7F4F, dark: 0x5FD68F)
private let successWash = adaptiveColor(light: 0xE6F5EC, dark: 0x1F3A2B)

struct OnboardingView: View {
  @ObservedObject var model: OnboardingModel

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 20) {
        if model.justGranted {
          Banner(text: "Accessibility access is on. Now try a shortcut.")
        }
        Spacer(minLength: 0)
        switch model.step {
        case .keyboard:
          KeyboardStep(model: model)
        case .permission:
          PermissionStep(model: model)
        case .lesson(let index):
          LessonStep(
            lesson: OnboardingModel.lessons[index],
            shortcuts: model.shortcuts,
            isComplete: model.completedLessons.contains(index),
            style: model.keyboardStyle)
        case .done:
          DoneStep()
        }
        Spacer(minLength: 0)
        if model.step != .permission && model.step != .keyboard {
          ProgressBar(value: model.progress)
            .frame(width: 220, height: 5)
        }
      }
      .padding(.horizontal, 36)
      .padding(.top, 36)
      .padding(.bottom, 20)

      Divider()

      HStack {
        if model.step != .done {
          Button("Skip the tour") { model.onClose() }
            .buttonStyle(LinkButtonStyle())
        }
        Spacer()
        switch model.step {
        case .keyboard, .permission:
          EmptyView()
        case .lesson(let index):
          Button(OnboardingModel.lessons[index].nextTitle) { model.next() }
            .keyboardShortcut(.defaultAction)
        case .done:
          Button("Open Settings") {
            model.delegate?.onboardingShowSettings()
            model.onClose()
          }
          Button("Done") { model.onClose() }
            .keyboardShortcut(.defaultAction)
        }
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 14)
    }
    .frame(minWidth: 460, minHeight: 420)
  }
}

struct Banner: View {
  let text: String

  var body: some View {
    HStack(spacing: 8) {
      Text("✓").font(.system(size: 13, weight: .bold))
      Text(text).font(.system(size: 12.5, weight: .medium))
      Spacer(minLength: 0)
    }
    .foregroundColor(successGreen)
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(RoundedRectangle(cornerRadius: 9).fill(successWash))
  }
}

struct KeyboardStep: View {
  @ObservedObject var model: OnboardingModel

  var body: some View {
    VStack(spacing: 14) {
      Text("Which keyboard do you use?")
        .font(.system(size: 22, weight: .bold))
        .multilineTextAlignment(.center)
      Text("\(appDisplayName) writes its shortcuts with the key names on your keyboard. You can change this later in Settings.")
        .font(.system(size: 13))
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 420)
      HStack(spacing: 16) {
        KeyboardChoice(style: .mac, keys: "⌃ Control   ⌥ Option   ⌘ Command") { model.choose(.mac) }
        KeyboardChoice(style: .pc, keys: "Ctrl   Alt   Win") { model.choose(.pc) }
      }
      .padding(.top, 8)
    }
  }
}

struct KeyboardChoice: View {
  let style: KeyboardStyle
  let keys: String
  let onChoose: () -> Void

  var body: some View {
    Button(action: onChoose) {
      VStack(spacing: 8) {
        Text(style == .mac ? "Mac keyboard" : "PC / Windows keyboard")
          .font(.system(size: 14, weight: .semibold))
          .foregroundColor(.primary)
        Text(keys)
          .font(.system(size: 12))
          .foregroundColor(.secondary)
      }
      .frame(width: 220, height: 84)
      .background(
        RoundedRectangle(cornerRadius: 10)
          .fill(Color(NSColor.controlBackgroundColor))
      )
      .overlay(
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
      )
      .contentShape(RoundedRectangle(cornerRadius: 10))
    }
    .buttonStyle(PlainButtonStyle())
  }
}

struct PermissionStep: View {
  @ObservedObject var model: OnboardingModel

  var body: some View {
    VStack(spacing: 14) {
      Text("Let \(appDisplayName) move your windows")
        .font(.system(size: 22, weight: .bold))
        .multilineTextAlignment(.center)
      Text("macOS needs you to turn on Accessibility access for \(appDisplayName). Open System Settings, find \(appDisplayName) under Privacy & Security › Accessibility, and switch it on. This window moves on by itself once it's on.")
        .font(.system(size: 13))
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 440)
      AccessibilityIllustration()
        .padding(.top, 4)
      Button("Open System Settings") {
        model.delegate?.onboardingOpenAccessibilitySettings()
      }
      .keyboardShortcut(.defaultAction)
      .padding(.top, 6)
    }
  }
}

/// A drawing of today's System Settings › Privacy & Security › Accessibility list with Lens's
/// switch turned on, so people know what to look for. Drawn rather than a screenshot, so it follows
/// light and dark mode and never goes stale with the app's name or icon.
struct AccessibilityIllustration: View {
  private let rowFill = Color.primary.opacity(0.05)

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Text("‹  ›")
          .font(.system(size: 12, weight: .semibold))
          .foregroundColor(.secondary)
        Text("Accessibility")
          .font(.system(size: 13, weight: .bold))
        Spacer()
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 10)
      Text("Allow the applications below to control your computer.")
        .font(.system(size: 11))
        .foregroundColor(.secondary)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
      VStack(spacing: 0) {
        row(icon: nil, name: "Another app", isOn: false, isHighlighted: false)
        Divider().padding(.leading, 44)
        row(icon: NSApp.applicationIconImage, name: appDisplayName, isOn: true, isHighlighted: true)
      }
      .background(RoundedRectangle(cornerRadius: 8).fill(rowFill))
      .padding(.horizontal, 10)
      .padding(.bottom, 10)
    }
    .frame(width: 400)
    .background(
      RoundedRectangle(cornerRadius: 12)
        .fill(Color(NSColor.windowBackgroundColor))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 12)
        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
    )
    .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 3)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("System Settings, Accessibility: turn on the switch next to \(appDisplayName).")
  }

  private func row(icon: NSImage?, name: String, isOn: Bool, isHighlighted: Bool) -> some View {
    HStack(spacing: 10) {
      Group {
        if let icon = icon {
          Image(nsImage: icon).resizable()
        } else {
          RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.35))
        }
      }
      .frame(width: 22, height: 22)
      Text(name)
        .font(.system(size: 12.5, weight: isHighlighted ? .semibold : .regular))
        .foregroundColor(isHighlighted ? .primary : .secondary)
      Spacer()
      if isHighlighted {
        Text("Turn this on")
          .font(.system(size: 10.5, weight: .semibold))
          .foregroundColor(panelAccent)
      }
      ZStack(alignment: isOn ? .trailing : .leading) {
        Capsule()
          .fill(isOn ? Color.accentColor : Color.secondary.opacity(0.3))
        Circle()
          .fill(Color.white)
          .padding(2)
      }
      .frame(width: 30, height: 17)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(RoundedRectangle(cornerRadius: 8).fill(isHighlighted ? panelAccentWash : Color.clear))
  }
}

/// The window that asks for Accessibility access after the first-run tour: a short explanation, the
/// illustration and the buttons. It closes itself once access is granted.
@objc(SpectacleAccessibilityDialog)
public final class SpectacleAccessibilityDialog: NSObject {
  private var window: NSWindow?
  private let permission = SpectacleAccessibilityPermission()

  /// Opens Privacy & Security › Accessibility in System Settings.
  var openSettings: () -> Void = {}

  @objc public func showIfNeeded() {
    if SpectacleAccessibilityPermission.isGranted {
      return
    }
    let window = self.window ?? makeWindow()
    window.center()
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    permission.waitUntilGranted(checkingEvery: 1.0) { [weak self] in
      self?.window?.orderOut(nil)
    }
  }

  private func makeWindow() -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
      styleMask: [.titled, .closable, .fullSizeContentView],
      backing: .buffered,
      defer: true
    )
    window.titlebarAppearsTransparent = true
    window.title = ""
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: AccessibilityDialogView(
      openSettings: { [weak self] in self?.openSettings() },
      quit: { NSApp.terminate(nil) }))
    self.window = window
    return window
  }
}

struct AccessibilityDialogView: View {
  let openSettings: () -> Void
  let quit: () -> Void

  var body: some View {
    VStack(spacing: 14) {
      Text("\(appDisplayName) needs Accessibility access to move your windows")
        .font(.system(size: 17, weight: .bold))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
      Text("Open System Settings › Privacy & Security › Accessibility and turn on \(appDisplayName). This window closes by itself once it's on. If \(appDisplayName) is already on but this window stays, select it, remove it with the − button, and turn it on again.")
        .font(.system(size: 12.5))
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 440)
      AccessibilityIllustration()
        .padding(.vertical, 6)
      HStack(spacing: 12) {
        Button("Quit \(appDisplayName)", action: quit)
        Button("Open System Settings", action: openSettings)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(.horizontal, 30)
    .padding(.top, 34)
    .padding(.bottom, 24)
    .frame(width: 520)
  }
}

struct LessonStep: View {
  let lesson: OnboardingLesson
  let shortcuts: [String: String]
  let isComplete: Bool
  let style: KeyboardStyle

  private var rows: [(label: String?, shortcut: String)] {
    lesson.shortcutNames.enumerated().compactMap { index, name -> (label: String?, shortcut: String)? in
      guard let shortcut = shortcuts[name] else {
        return nil
      }
      return (index < lesson.rowLabels.count ? lesson.rowLabels[index] : nil, shortcut)
    }
  }

  var body: some View {
    VStack(spacing: 14) {
      Text(lesson.heading)
        .font(.system(size: 22, weight: .bold))
        .multilineTextAlignment(.center)
      Text(lesson.detail)
        .font(.system(size: 13))
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 420)
      if !rows.isEmpty {
        VStack(spacing: 14) {
          ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            VStack(spacing: 6) {
              if let label = row.label {
                Text(label)
                  .font(.system(size: 12, weight: .semibold))
                  .foregroundColor(.secondary)
              }
              HStack(alignment: .top, spacing: 8) {
                ForEach(Array(keycaps(for: row.shortcut).enumerated()), id: \.offset) { _, key in
                  Keycap(label: key, style: style)
                }
              }
            }
          }
        }
        .padding(.top, 8)
      } else {
        Text("This action has no shortcut. You can add one in Settings.")
          .font(.system(size: 12))
          .foregroundColor(.secondary)
      }
      if lesson.showsUndoTip, let undo = shortcuts["UndoLastMove"] {
        Text("Changed your mind? Undo (\(style.format(undo))) puts a window back where it was, one move at a time.")
          .font(.system(size: 11.5))
          .foregroundColor(.secondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 420)
      }
      Text(isComplete ? "Nice. Try it again, or move on." : rows.count > 1 ? "Press either set of keys." : "Press the keys above.")
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(isComplete ? successGreen : .secondary)
    }
  }
}

/// Splits a shortcut's display string into keycaps: one per modifier symbol, then the key.
func keycaps(for shortcut: String) -> [String] {
  let modifiers: Set<Character> = ["⌃", "⌥", "⇧", "⌘"]
  var caps: [String] = []
  var key = ""
  for character in shortcut {
    if modifiers.contains(character) && key.isEmpty {
      caps.append(String(character))
    } else {
      key.append(character)
    }
  }
  if !key.isEmpty {
    caps.append(key)
  }
  return caps
}

/// Which keyboard people use: a Mac keyboard, or a PC keyboard where Ctrl, Alt and the Windows key
/// stand in for Control, Option and Command. Picked in the welcome tour and in Settings; it only
/// changes how shortcuts are written.
enum KeyboardStyle: String, CaseIterable {
  case mac
  case pc

  static let defaultsKey = "LensKeyboardStyle"

  /// Posted when the keyboard changes, so open windows can rewrite their shortcuts.
  static let changedNotificationName = "LensKeyboardStyleChangedNotification"

  static var current: KeyboardStyle {
    get { UserDefaults.standard.string(forKey: defaultsKey).flatMap(KeyboardStyle.init(rawValue:)) ?? .mac }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
  }

  var title: String {
    switch self {
    case .mac: return "Mac keyboard"
    case .pc: return "PC keyboard"
    }
  }

  /// The name of a modifier symbol on this keyboard, or nil for a key that is not a modifier.
  func modifierName(_ symbol: String) -> String? {
    switch (self, symbol) {
    case (.mac, "⌃"): return "⌃ Control"
    case (.mac, "⌥"): return "⌥ Option"
    case (.mac, "⇧"): return "⇧ Shift"
    case (.mac, "⌘"): return "⌘ Command"
    case (.pc, "⌃"): return "Ctrl"
    case (.pc, "⌥"): return "Alt"
    case (.pc, "⇧"): return "Shift"
    case (.pc, "⌘"): return "Win"
    default: return nil
    }
  }

  /// A shortcut's display string, such as "⌃⌘→", written for this keyboard. Mac keeps the symbols;
  /// PC spells it out as "Ctrl+Win+→".
  func format(_ shortcut: String) -> String {
    guard self == .pc else {
      return shortcut
    }
    return keycaps(for: shortcut).map { modifierName($0) ?? $0 }.joined(separator: "+")
  }
}

/// The text on a keycap: modifiers spelled out for the keyboard, other keys as they are.
func keycapTitle(for label: String, style: KeyboardStyle) -> String {
  style.modifierName(label) ?? label
}

struct Keycap: View {
  let label: String
  let style: KeyboardStyle

  var body: some View {
    cap
  }

  private var cap: some View {
    let title = keycapTitle(for: label, style: style)
    return Text(title)
      .font(.system(size: title.count > 1 ? 17 : 22, weight: .medium))
      .frame(minWidth: 52, minHeight: 52)
      .padding(.horizontal, title.count > 1 ? 14 : 0)
      .background(
        RoundedRectangle(cornerRadius: 10)
          .fill(Color(NSColor.controlBackgroundColor))
          .shadow(color: Color.black.opacity(0.18), radius: 0, x: 0, y: 2)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
      )
  }
}

struct DoneStep: View {
  var body: some View {
    VStack(spacing: 14) {
      Text("You're all set")
        .font(.system(size: 22, weight: .bold))
      Text("\(appDisplayName) lives in the menu bar. Click its icon for the layout grid, or right-click it for the full menu. Change any shortcut in Settings.")
        .font(.system(size: 13))
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 420)
    }
  }
}

struct ProgressBar: View {
  let value: Double

  var body: some View {
    GeometryReader { geometry in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.primary.opacity(0.1))
        Capsule()
          .fill(panelAccent)
          .frame(width: geometry.size.width * CGFloat(min(max(value, 0), 1)))
      }
    }
    .animation(.easeOut(duration: 0.2), value: value)
  }
}
