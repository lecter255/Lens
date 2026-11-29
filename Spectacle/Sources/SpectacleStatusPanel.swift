import AppKit
import SwiftUI

/// What the menu bar panel asks of the rest of the app. The app delegate implements it.
@objc(SpectacleStatusPanelDelegate)
public protocol SpectacleStatusPanelDelegate: AnyObject {
  /// Performs a `WindowAction` raw value on the frontmost window, as its shortcut would.
  func statusPanelPerformAction(_ actionName: String)
  /// Lays out a half or corner at a specific size.
  func statusPanelPerformAction(_ actionName: String, fractionNumerator: Double, fractionDenominator: Double)
  func statusPanelUndo()
  func statusPanelRedo()
  func statusPanelShowPreferences()
  /// Pops up the Pause menu (shortcuts off for an hour, or in the frontmost app) at `point`, in
  /// screen coordinates.
  func statusPanelShowPauseMenu(at point: CGPoint)
  /// Whether shortcuts are off right now: paused for an hour, or off in the frontmost app.
  func statusPanelShortcutsArePaused() -> Bool
  /// The frontmost window's frame in accessibility coordinates (top-left origin), or `CGRect.null`.
  func statusPanelFrontmostWindowRect() -> CGRect
  /// Display strings for the current shortcuts, keyed by `WindowAction` raw value.
  func statusPanelShortcutDisplayStrings() -> [String: String]
}

/// The panel that drops down from the status item: a grid of every layout for the frontmost window,
/// its current size, Undo and Redo, and a row of app controls (settings, snap HUD, appearance,
/// pause, about) above Quit. It replaces the old status menu.
///
/// It is a non-activating panel rather than an `NSPopover`, so clicking in it never brings
/// Spectacle to the front: the window being moved stays the frontmost one.
@objc(SpectacleStatusPanel)
public final class SpectacleStatusPanel: NSObject {
  @objc public weak var delegate: SpectacleStatusPanelDelegate?

  private let model = StatusPanelModel()
  private var panel: NSPanel?
  private var eventMonitors: [Any] = []

  @objc public var isShown: Bool {
    panel?.isVisible ?? false
  }

  /// Shows the panel below `button`, or hides it if it is already showing.
  @objc(toggleRelativeToButton:)
  public func toggle(relativeTo button: NSStatusBarButton) {
    if isShown {
      close()
    } else {
      show(relativeTo: button)
    }
  }

  @objc public func close() {
    eventMonitors.forEach(NSEvent.removeMonitor)
    eventMonitors.removeAll()
    panel?.orderOut(nil)
  }

  /// Shows the panel at the top of the screen with the mouse, for the keyboard shortcut when there
  /// is no menu bar icon to hang it from. Hides it if it is already showing.
  @objc public func toggleWithoutButton() {
    if isShown {
      close()
      return
    }
    refresh()
    let panel = self.panel ?? makePanel()
    guard let hostingView = panel.contentView?.subviews.first else {
      return
    }
    let size = hostingView.fittingSize
    let mouse = NSEvent.mouseLocation
    let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    let screenFrame = screen?.visibleFrame ?? .zero
    let origin = CGPoint(x: (screenFrame.midX - size.width / 2).rounded(), y: screenFrame.maxY - 8 - size.height)
    panel.setFrame(CGRect(origin: origin, size: size), display: true)
    present(panel)
    startMonitoringEvents(ignoring: nil)
  }

  /// Orders the panel in and gives it the keyboard without activating Lens, so the window being
  /// moved stays the frontmost one.
  private func present(_ panel: NSPanel) {
    panel.orderFrontRegardless()
    panel.makeKey()
  }

  /// Handles a key press while the panel has the keyboard. Returns false for keys it ignores.
  private func handleKey(_ event: NSEvent) -> Bool {
    let flags = event.modifierFlags
    let key = PanelKeyboard.key(
      keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers ?? "",
      command: flags.contains(.command), shift: flags.contains(.shift), option: flags.contains(.option),
      control: flags.contains(.control))
    switch key {
    case .move(let direction):
      model.focusedAction = PanelKeyboard.move(from: model.focusedAction, direction, filter: model.filter)
    case .apply:
      if let action = model.focusedAction, model.matchesFilter(action) {
        perform(.action(action))
      }
    case .escape:
      if model.filter.isEmpty {
        close()
      } else {
        model.filter = ""
      }
    case .deleteBackward:
      if !model.filter.isEmpty {
        model.filter.removeLast()
        focusFirstMatch()
      }
    case .type(let text):
      model.filter += text
      focusFirstMatch()
    case .undo:
      perform(.undo)
    case .redo:
      perform(.redo)
    case .quit:
      perform(.quit)
    case .ignore:
      return false
    }
    return true
  }

  private func focusFirstMatch() {
    if let current = model.focusedAction, model.matchesFilter(current) {
      return
    }
    model.focusedAction = PanelKeyboard.tiles.first(where: model.matchesFilter)
  }

  private func show(relativeTo button: NSStatusBarButton) {
    refresh()
    let panel = self.panel ?? makePanel()
    guard let hostingView = panel.contentView?.subviews.first else {
      return
    }
    let size = hostingView.fittingSize
    let buttonFrame = button.window.map { $0.convertToScreen(button.convert(button.bounds, to: nil)) }
      ?? .zero
    let screenFrame = (button.window?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
    var origin = CGPoint(x: (buttonFrame.midX - size.width / 2).rounded(), y: buttonFrame.minY - 6 - size.height)
    origin.x = min(max(origin.x, screenFrame.minX + 8), screenFrame.maxX - size.width - 8)
    panel.setFrame(CGRect(origin: origin, size: size), display: true)
    present(panel)
    startMonitoringEvents(ignoring: button)
  }

  /// Reads the frontmost app, its window's layout and the shortcuts again.
  private func refresh() {
    model.appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""
    let style = KeyboardStyle.current
    model.shortcuts = (delegate?.statusPanelShortcutDisplayStrings() ?? [:]).mapValues { style.format($0) }
    model.match = currentMatch()
    model.snapHUDEnabled = SpectacleSnapHUD.isEnabled
    model.appearance = SpectacleAppearance.shared.preference
    model.isPaused = delegate?.statusPanelShortcutsArePaused() ?? false
    model.filter = ""
    model.focusedAction = model.match?.action ?? PanelKeyboard.tiles.first
    model.workspaces = (0..<WorkspaceLayout.slotCount).map { slot in
      let workspace = LensWorkspaces.shared.slots[safe: slot] ?? nil
      return WorkspaceChip(
        slot: slot,
        name: LensWorkspaces.shared.name(slot: slot),
        isEmpty: workspace?.windows.isEmpty ?? true,
        shortcut: model.shortcuts[LensCommand.allCases.first { $0.workspaceSlot == slot && !$0.isSaveWorkspace }?.rawValue ?? ""])
    }
  }

  private func currentMatch() -> LayoutMatch? {
    guard let axRect = delegate?.statusPanelFrontmostWindowRect(), !axRect.isNull,
      let primaryScreen = NSScreen.screens.first
    else {
      return nil
    }
    // Accessibility frames have a top-left origin on the primary screen; AppKit's are bottom-left.
    var window = axRect
    window.origin.y = primaryScreen.frame.height - axRect.maxY
    let center = CGPoint(x: window.midX, y: window.midY)
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) else {
      return nil
    }
    return LayoutMatch.match(
      window: Rect(window), screen: Rect(screen.visibleFrame), gap: LayoutSettings.gap,
      customRegions: LayoutSettings.customRegions)
  }

  private func perform(_ command: StatusPanelCommand) {
    guard let delegate = delegate else {
      return
    }
    switch command {
    case .action(let action):
      delegate.statusPanelPerformAction(action.rawValue)
    case .size(let action, let fraction):
      delegate.statusPanelPerformAction(
        action.rawValue, fractionNumerator: fraction.numerator, fractionDenominator: fraction.denominator)
    case .restoreWorkspace(let slot):
      close()
      delegate.statusPanelPerformAction(LensCommand.allCases.first { $0.workspaceSlot == slot && !$0.isSaveWorkspace }?.rawValue ?? "")
      return
    case .saveWorkspace(let slot):
      close()
      delegate.statusPanelPerformAction(LensCommand.allCases.first { $0.workspaceSlot == slot && $0.isSaveWorkspace }?.rawValue ?? "")
      return
    case .undo:
      delegate.statusPanelUndo()
    case .redo:
      delegate.statusPanelRedo()
    case .preferences:
      close()
      delegate.statusPanelShowPreferences()
      return
    case .toggleSnapHUD:
      SpectacleSnapHUD.isEnabled.toggle()
      model.snapHUDEnabled = SpectacleSnapHUD.isEnabled
      return
    case .appearanceMenu:
      showAppearanceMenu()
      return
    case .pauseMenu:
      delegate.statusPanelShowPauseMenu(at: NSEvent.mouseLocation)
      model.isPaused = delegate.statusPanelShortcutsArePaused()
      return
    case .about:
      close()
      NSApp.activate(ignoringOtherApps: true)
      NSApp.orderFrontStandardAboutPanel(nil)
      return
    case .quit:
      NSApp.terminate(nil)
      return
    }
    // Window moves happen synchronously, so the new layout can be read straight away.
    model.match = currentMatch()
  }

  /// Pops up Match System, Light and Dark under the mouse. The menu runs until it closes.
  private func showAppearanceMenu() {
    let menu = NSMenu(title: "Appearance")
    for (index, preference) in AppearancePreference.allCases.enumerated() {
      let item = NSMenuItem(title: preference.title, action: #selector(chooseAppearance(_:)), keyEquivalent: "")
      item.target = self
      item.tag = index
      item.state = preference == SpectacleAppearance.shared.preference ? .on : .off
      menu.addItem(item)
    }
    menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
  }

  @objc private func chooseAppearance(_ sender: NSMenuItem) {
    let preferences = AppearancePreference.allCases
    guard preferences.indices.contains(sender.tag) else {
      return
    }
    SpectacleAppearance.shared.preference = preferences[sender.tag]
    model.appearance = SpectacleAppearance.shared.preference
  }

  private func startMonitoringEvents(ignoring button: NSStatusBarButton?) {
    // Keys typed while the panel has the keyboard. Handled keys are swallowed.
    if let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
      guard let self = self, let panel = self.panel, event.window === panel else {
        return event
      }
      return self.handleKey(event) ? nil : event
    }) {
      eventMonitors.append(monitor)
    }
    // Clicks anywhere outside the panel close it. Clicks on the status item toggle it themselves.
    if let monitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown], handler: { [weak self] _ in
        self?.close()
      })
    {
      eventMonitors.append(monitor)
    }
    // Escape closes it. The panel never becomes key, so watch keys system-wide; this needs the
    // accessibility access Spectacle already has.
    if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
      if event.keyCode == 53 {
        self?.close()
      }
    }) {
      eventMonitors.append(monitor)
    }
  }

  private func makePanel() -> NSPanel {
    let panel = KeyablePanel(
      contentRect: .zero,
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: true
    )
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.becomesKeyOnlyIfNeeded = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

    let background = NSVisualEffectView()
    background.material = .popover
    background.blendingMode = .behindWindow
    background.state = .active
    background.maskImage = roundedMask(radius: 14)

    let view = StatusPanelView(model: model) { [weak self] command in
      self?.perform(command)
    }
    let hostingView = NSHostingView(rootView: view)
    hostingView.translatesAutoresizingMaskIntoConstraints = false
    background.addSubview(hostingView)
    NSLayoutConstraint.activate([
      hostingView.leadingAnchor.constraint(equalTo: background.leadingAnchor),
      hostingView.trailingAnchor.constraint(equalTo: background.trailingAnchor),
      hostingView.topAnchor.constraint(equalTo: background.topAnchor),
      hostingView.bottomAnchor.constraint(equalTo: background.bottomAnchor),
    ])
    panel.contentView = background
    self.panel = panel
    return panel
  }
}

/// A stretchable rounded-rectangle mask, so a blur gets rounded corners at any size.
func roundedMask(radius: CGFloat) -> NSImage {
  let edge = radius * 2 + 1
  let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
    NSColor.black.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    return true
  }
  image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
  image.resizingMode = .stretch
  return image
}

/// A color with separate light and dark values, following the app's appearance.
func adaptiveColor(light: UInt32, dark: UInt32) -> Color {
  func make(_ hex: UInt32) -> NSColor {
    NSColor(
      srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1)
  }
  return Color(NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? make(dark) : make(light)
  })
}

enum StatusPanelCommand {
  case action(WindowAction)
  case restoreWorkspace(Int)
  case saveWorkspace(Int)
  case size(WindowAction, Fraction)
  case undo
  case redo
  case preferences
  case toggleSnapHUD
  case appearanceMenu
  case pauseMenu
  case about
  case quit
}

final class StatusPanelModel: ObservableObject {
  /// The tile with the keyboard focus ring.
  @Published var focusedAction: WindowAction?
  /// Letters typed while the panel is open; tiles whose names don't contain them are dimmed.
  @Published var filter = ""

  func matchesFilter(_ action: WindowAction) -> Bool {
    PanelKeyboard.matches(action, filter: filter)
  }

  var filterMatchCount: Int {
    PanelKeyboard.tiles.filter(matchesFilter).count
  }

  @Published var workspaces: [WorkspaceChip] = []
  @Published var appName = ""
  @Published var match: LayoutMatch?
  @Published var shortcuts: [String: String] = [:]
  @Published var snapHUDEnabled = true
  @Published var appearance = AppearancePreference.system
  @Published var isPaused = false
}

let panelAccent = adaptiveColor(light: 0x5B4BD6, dark: 0xA79CFF)
let panelAccentWash = adaptiveColor(light: 0xEFEDFB, dark: 0x332E52)
private let stripBackground = adaptiveColor(light: 0xF4F2FD, dark: 0x262338)

struct StatusPanelView: View {
  @ObservedObject var model: StatusPanelModel
  let perform: (StatusPanelCommand) -> Void

  private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 1) {
        Text("Move front window")
          .font(.system(size: 13, weight: .semibold))
        if !model.appName.isEmpty {
          Text(model.appName)
            .font(.system(size: 11.5))
            .foregroundColor(.secondary)
        }
      }

      LazyVGrid(columns: columns, spacing: 8) {
        ForEach(PanelKeyboard.tiles, id: \.self) { action in
          LayoutTile(
            action: action,
            shortcut: model.shortcuts[action.rawValue],
            isCurrent: model.match?.action == action,
            isFocused: model.focusedAction == action,
            isDimmed: !model.matchesFilter(action)
          ) {
            perform(.action(action))
          }
        }
      }

      if !model.filter.isEmpty {
        HStack(spacing: 4) {
          Text("Filter:")
            .foregroundColor(.secondary)
          Text(model.filter)
            .fontWeight(.medium)
          Spacer()
          Text(model.filterMatchCount == 1 ? "1 match" : "\(model.filterMatchCount) matches")
            .foregroundColor(.secondary)
        }
        .font(.system(size: 11.5))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.06)))
      }

      if let match = model.match, match.action.resizeMirror != nil {
        SizeStrip(match: match, shortcut: model.shortcuts[match.action.rawValue]) { fraction in
          perform(.size(match.action, fraction))
        }
      }

      if !model.workspaces.isEmpty {
        VStack(alignment: .leading, spacing: 5) {
          Text("Workspaces")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
          HStack(spacing: 6) {
            ForEach(model.workspaces, id: \.slot) { chip in
              WorkspaceChipView(chip: chip) {
                perform(chip.isEmpty ? .saveWorkspace(chip.slot) : .restoreWorkspace(chip.slot))
              } onSave: {
                perform(.saveWorkspace(chip.slot))
              }
            }
          }
        }
      }

      HStack(spacing: 6) {
        PanelButton(title: "Undo", shortcut: model.shortcuts[SpectacleWindowPositionManager.undoAction]) {
          perform(.undo)
        }
        PanelButton(title: "Redo", shortcut: model.shortcuts[SpectacleWindowPositionManager.redoAction]) {
          perform(.redo)
        }
      }

      Divider()

      HStack(spacing: 4) {
        FooterButton(symbol: "keyboard", title: "Shortcuts", help: "Edit Shortcuts…") {
          perform(.preferences)
        }
        FooterButton(
          symbol: "rectangle.bottomthird.inset.filled", title: "Snap HUD",
          help: model.snapHUDEnabled ? "Snap HUD is on. Click to turn it off." : "Snap HUD is off. Click to turn it on.",
          isOn: model.snapHUDEnabled
        ) {
          perform(.toggleSnapHUD)
        }
        FooterButton(
          symbol: "circle.lefthalf.fill", title: model.appearance.shortTitle,
          help: "Appearance: \(model.appearance.title)"
        ) {
          perform(.appearanceMenu)
        }
        FooterButton(
          symbol: model.isPaused ? "pause.circle.fill" : "pause.circle", title: model.isPaused ? "Paused" : "Pause",
          help: "Turn shortcuts off for an hour, or in this app", isOn: model.isPaused
        ) {
          perform(.pauseMenu)
        }
        FooterButton(symbol: "info.circle", title: "About", help: "About \(appDisplayName)") {
          perform(.about)
        }
      }

      Text("Arrows move · Return applies · type to filter · ⌘Z undo · Esc closes")
        .font(.system(size: 10))
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity)

      MenuRow(title: "Quit \(appDisplayName)", detail: "⌘Q") { perform(.quit) }
    }
    .padding(14)
    .frame(width: 360)
  }
}

struct LayoutTile: View {
  let action: WindowAction
  let shortcut: String?
  let isCurrent: Bool
  var isFocused = false
  var isDimmed = false
  let onTap: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      VStack(spacing: 5) {
        TileIcon(action: action, isCurrent: isCurrent)
          .frame(width: 40, height: 27)
        Text(action.shortTitle)
          .font(.system(size: 10.5, weight: isCurrent ? .semibold : .regular))
          .foregroundColor(isCurrent ? panelAccent : .primary)
          .lineLimit(1)
        ShortcutLabel(shortcut: shortcut, isCurrent: isCurrent)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 7)
      .padding(.horizontal, 3)
      .background(
        RoundedRectangle(cornerRadius: 9)
          .fill(isCurrent ? panelAccentWash : (isHovered ? Color.primary.opacity(0.06) : Color.clear))
      )
      .overlay(
        RoundedRectangle(cornerRadius: 9)
          .strokeBorder(panelAccent, lineWidth: isFocused ? 2 : 0)
      )
      .opacity(isDimmed ? 0.3 : 1)
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
    .help(shortcut.map { "\(action.title)  \($0)" } ?? action.title)
  }
}

struct TileIcon: View {
  let action: WindowAction
  let isCurrent: Bool

  var body: some View {
    GeometryReader { geometry in
      let inset: CGFloat = 2.5
      let inner = CGSize(width: geometry.size.width - inset * 2, height: geometry.size.height - inset * 2)
      ZStack(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 4)
          .strokeBorder(Color.secondary.opacity(isCurrent ? 0.9 : 0.5), lineWidth: 1.25)
        if let region = action.region(customRegions: LayoutSettings.customRegions) ?? action.iconRegion {
          RoundedRectangle(cornerRadius: 2)
            .fill(isCurrent ? panelAccent : Color.secondary.opacity(0.55))
            .frame(width: inner.width * CGFloat(region.width), height: inner.height * CGFloat(region.height))
            .offset(x: inset + inner.width * CGFloat(region.x), y: inset + inner.height * CGFloat(region.y))
        } else {
          Image(systemName: action.tileSymbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(isCurrent ? panelAccent : .secondary)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
      }
    }
  }
}

extension WindowAction {
  /// The SF Symbol drawn inside the screen outline of a tile that has no `iconRegion`.
  var tileSymbol: String {
    switch self {
    case .larger: return "arrow.up.left.and.arrow.down.right"
    case .smaller: return "arrow.down.right.and.arrow.up.left"
    case .nextDisplay: return "arrow.right"
    case .previousDisplay: return "arrow.left"
    default: return "questionmark"
    }
  }
}

extension AppearancePreference {
  /// A one-word name that fits under a footer button.
  var shortTitle: String {
    switch self {
    case .system: return "Auto"
    default: return title
    }
  }
}

struct SizeStrip: View {
  let match: LayoutMatch
  let shortcut: String?
  let onPick: (Fraction) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(match.action.title)
          .font(.system(size: 12, weight: .semibold))
        Spacer()
        if let shortcut = shortcut {
          Text(shortcut)
            .font(.system(size: 11.5))
            .foregroundColor(.secondary)
        }
      }
      HStack(spacing: 6) {
        ForEach(ResizeSession.sizes, id: \.self) { fraction in
          let isCurrent = fraction == match.fraction
          Button {
            onPick(fraction)
          } label: {
            Text(fraction.glyph)
              .font(.system(size: 13, weight: isCurrent ? .bold : .regular))
              .foregroundColor(isCurrent ? .white : .primary)
              .frame(maxWidth: .infinity, minHeight: 24)
              .background(
                RoundedRectangle(cornerRadius: 7)
                  .fill(isCurrent ? panelAccent : Color.primary.opacity(0.07))
              )
              .contentShape(Rectangle())
          }
          .buttonStyle(PlainButtonStyle())
        }
      }
      Text("Hold the keys and press again to shrink, or the opposite arrow to grow.")
        .font(.system(size: 10.5))
        .foregroundColor(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(10)
    .background(RoundedRectangle(cornerRadius: 10).fill(stripBackground))
  }
}

/// A shortcut in small grey type under a tile or button, such as "⌥⌘←" or "Alt+Win+←". Unbound
/// shortcuts show a dash, so every tile keeps the same height.
struct ShortcutLabel: View {
  let shortcut: String?
  var isCurrent = false

  var body: some View {
    Text(shortcut ?? "–")
      .font(.system(size: 9.5, weight: .medium).monospacedDigit())
      .foregroundColor(isCurrent ? panelAccent.opacity(0.85) : .secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .opacity(shortcut == nil ? 0.5 : 1)
  }
}

struct PanelButton: View {
  let title: String
  let shortcut: String?
  let onTap: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      VStack(spacing: 1) {
        Text(title)
          .font(.system(size: 11.5, weight: .medium))
        ShortcutLabel(shortcut: shortcut)
      }
      .padding(.horizontal, 4)
      .frame(maxWidth: .infinity, minHeight: 36)
      .background(
        RoundedRectangle(cornerRadius: 7)
          .fill(Color.primary.opacity(isHovered ? 0.11 : 0.06))
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
    .help(shortcut.map { "\(title)  \($0)" } ?? title)
  }
}

/// A small icon-and-caption button in the row above Quit. `isOn` tints it, for toggles.
struct FooterButton: View {
  let symbol: String
  let title: String
  let help: String
  var isOn = false
  let onTap: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      VStack(spacing: 3) {
        Image(systemName: symbol)
          .font(.system(size: 13, weight: .medium))
          .frame(height: 16)
        Text(title)
          .font(.system(size: 10))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .foregroundColor(isOn ? panelAccent : .primary)
      .frame(maxWidth: .infinity, minHeight: 40)
      .background(
        RoundedRectangle(cornerRadius: 7)
          .fill(isOn ? panelAccentWash : Color.primary.opacity(isHovered ? 0.08 : 0))
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
    .help(help)
  }
}

struct MenuRow: View {
  let title: String
  let detail: String?
  let onTap: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      HStack {
        Text(title)
          .font(.system(size: 13))
          .foregroundColor(isHovered ? .white : .primary)
        Spacer()
        if let detail = detail {
          Text(detail)
            .font(.system(size: 12))
            .foregroundColor(isHovered ? .white.opacity(0.85) : .secondary)
        }
      }
      .padding(.horizontal, 8)
      .frame(minHeight: 24)
      .background(
        RoundedRectangle(cornerRadius: 5)
          .fill(isHovered ? Color(NSColor.selectedContentBackgroundColor) : Color.clear)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
  }
}

/// A borderless panel that can take the keyboard (borderless windows normally can't), so the arrow
/// keys and typing reach the layout grid. It is non-activating, so taking the keyboard doesn't bring
/// Lens to the front.
final class KeyablePanel: NSPanel {
  override var canBecomeKey: Bool { true }
}

struct WorkspaceChip {
  let slot: Int
  let name: String
  let isEmpty: Bool
  let shortcut: String?
}

/// A saved workspace under the grid: click to restore it, or to save into it while it is empty.
/// Right-click to save the current windows over it.
struct WorkspaceChipView: View {
  let chip: WorkspaceChip
  let onTap: () -> Void
  let onSave: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      VStack(alignment: .leading, spacing: 1) {
        Text(chip.isEmpty ? "+ Save here" : chip.name)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundColor(chip.isEmpty ? .secondary : .primary)
          .lineLimit(1)
        ShortcutLabel(shortcut: chip.isEmpty ? chip.name : chip.shortcut)
      }
      .padding(.horizontal, 8)
      .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 7)
          .fill(Color.primary.opacity(isHovered ? 0.11 : 0.06))
      )
      .overlay(
        RoundedRectangle(cornerRadius: 7)
          .strokeBorder(Color.secondary.opacity(chip.isEmpty ? 0.5 : 0), style: StrokeStyle(lineWidth: 1, dash: [3]))
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
    .contextMenu {
      Button("Save Current Windows Here", action: onSave)
      if !chip.isEmpty {
        Button("Restore", action: onTap)
      }
    }
    .help(chip.isEmpty ? "Save the windows on screen as \(chip.name)" : "Restore \(chip.name). Right-click to save over it.")
  }
}
