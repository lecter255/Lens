import AppKit
import SwiftUI

/// What the menu bar panel asks of the rest of the app. The app delegate implements it.
@objc(LensStatusPanelDelegate)
public protocol LensStatusPanelDelegate: AnyObject {
  /// Performs a `WindowAction` raw value on the frontmost window, as its shortcut would.
  func statusPanelPerformAction(_ actionName: String)
  /// Lays out a half or corner at a specific size.
  func statusPanelPerformAction(_ actionName: String, fractionNumerator: Double, fractionDenominator: Double)
  func statusPanelUndo()
  func statusPanelRedo()
  /// Opens Settings on the Layouts tab, where shortcuts are edited.
  func statusPanelShowShortcuts()
  /// Opens Settings on the General tab.
  func statusPanelShowSettings()
  /// The frontmost window's frame in accessibility coordinates (top-left origin), or `CGRect.null`.
  func statusPanelFrontmostWindowRect() -> CGRect
  /// Display strings for the current shortcuts, keyed by `WindowAction` raw value.
  func statusPanelShortcutDisplayStrings() -> [String: String]
}

/// The panel that drops down from the status item: a grid of every layout for the frontmost window,
/// its current size, Undo and Redo, and a row of app controls (shortcuts, snap HUD, appearance,
/// settings, about) above Quit. It replaces the old status menu.
///
/// It is a non-activating panel rather than an `NSPopover`, so clicking in it never brings
/// Lens to the front: the window being moved stays the frontmost one.
@objc(LensStatusPanel)
public final class LensStatusPanel: NSObject {
  @objc public weak var delegate: LensStatusPanelDelegate?

  private let model = StatusPanelModel()
  private var panel: NSPanel?
  private var eventMonitors: [Any] = []
  private var updaterObserver: NSObjectProtocol?

  public override init() {
    super.init()
    model.update = UpdateBanner.current
    updaterObserver = NotificationCenter.default.addObserver(
      forName: LensUpdater.changedNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.updateBannerChanged()
    }
  }

  deinit {
    if let observer = updaterObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  /// Shows the update banner's new state, resizing the panel if it is open.
  private func updateBannerChanged() {
    let banner = UpdateBanner.current
    guard banner != model.update else {
      return
    }
    model.update = banner
    guard isShown else {
      return
    }
    // Let SwiftUI lay out the new banner first, then grow or shrink downwards from the top edge.
    DispatchQueue.main.async { [weak self] in
      guard let panel = self?.panel, let hostingView = panel.contentView?.subviews.first else {
        return
      }
      let size = hostingView.fittingSize
      var frame = panel.frame
      frame.origin.y = frame.maxY - size.height
      frame.size = size
      panel.setFrame(frame, display: true)
    }
  }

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
    model.snapHUDEnabled = LensSnapHUD.isEnabled
    model.appearance = LensAppearance.shared.preference
    model.update = UpdateBanner.current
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
    case .shortcuts:
      close()
      delegate.statusPanelShowShortcuts()
      return
    case .settings:
      close()
      delegate.statusPanelShowSettings()
      return
    case .toggleSnapHUD:
      LensSnapHUD.isEnabled.toggle()
      model.snapHUDEnabled = LensSnapHUD.isEnabled
      return
    case .appearanceMenu:
      showAppearanceMenu()
      return
    case .about:
      close()
      NSApp.activate(ignoringOtherApps: true)
      NSApp.orderFrontStandardAboutPanel(nil)
      return
    case .quit:
      NSApp.terminate(nil)
      return
    case .update(let command):
      performUpdate(command)
      return
    }
    // Window moves happen synchronously, so the new layout can be read straight away.
    model.match = currentMatch()
  }

  private func performUpdate(_ command: UpdateCommand) {
    let updater = LensUpdater.shared
    switch command {
    case .answerCheckQuestion(let allow):
      updater.answerCheckQuestion(allow)
      // Answering "no" only hides the banner, which posts no updater change.
      updateBannerChanged()
    case .install:
      if let release = updater.availableRelease {
        updater.install(release)
      }
    case .showNotes:
      if let release = updater.availableRelease {
        close()
        updater.showReleaseNotes(release)
      }
    case .copyInstallCommand:
      updater.copyInstallCommand()
      model.copiedInstallCommand = true
    case .dismissFailure:
      model.copiedInstallCommand = false
      updater.dismissFailure()
    }
  }

  /// Pops up Match System, Light and Dark under the mouse. The menu runs until it closes.
  private func showAppearanceMenu() {
    let menu = NSMenu(title: "Appearance")
    for (index, preference) in AppearancePreference.allCases.enumerated() {
      let item = NSMenuItem(title: preference.title, action: #selector(chooseAppearance(_:)), keyEquivalent: "")
      item.target = self
      item.tag = index
      item.state = preference == LensAppearance.shared.preference ? .on : .off
      menu.addItem(item)
    }
    menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
  }

  @objc private func chooseAppearance(_ sender: NSMenuItem) {
    let preferences = AppearancePreference.allCases
    guard preferences.indices.contains(sender.tag) else {
      return
    }
    LensAppearance.shared.preference = preferences[sender.tag]
    model.appearance = LensAppearance.shared.preference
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
    // accessibility access Lens already has.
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
  case shortcuts
  case settings
  case toggleSnapHUD
  case appearanceMenu
  case about
  case quit
  case update(UpdateCommand)
}

enum UpdateCommand {
  case answerCheckQuestion(Bool)
  case install
  case showNotes
  case copyInstallCommand
  case dismissFailure
}

/// The banner at the top of the panel about updates.
enum UpdateBanner: Equatable {
  /// The one-time question: may Lens check for updates when it starts?
  case ask
  case available(version: String)
  case updating(version: String)
  case failed(message: String)

  /// The banner for the updater's current state, or nil for none.
  static var current: UpdateBanner? {
    let updater = LensUpdater.shared
    switch updater.state {
    case .available(let release):
      return .available(version: release.version)
    case .updating(let release):
      return .updating(version: release.version)
    case .failed(let message):
      return .failed(message: message)
    case .idle, .checking:
      return updater.hasAnsweredCheckQuestion ? nil : .ask
    }
  }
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
  @Published var update: UpdateBanner?
  @Published var copiedInstallCommand = false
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
      if let banner = model.update {
        UpdateBannerView(banner: banner, copiedInstallCommand: model.copiedInstallCommand) { command in
          perform(.update(command))
        }
      }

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

      if let match = model.match, !match.action.sessionSizes.isEmpty {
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
        PanelButton(title: "Undo", shortcut: model.shortcuts[LensWindowPositionManager.undoAction]) {
          perform(.undo)
        }
        PanelButton(title: "Redo", shortcut: model.shortcuts[LensWindowPositionManager.redoAction]) {
          perform(.redo)
        }
      }

      Divider()

      HStack(spacing: 4) {
        FooterButton(symbol: "keyboard", title: "Shortcuts", help: "Edit Shortcuts…") {
          perform(.shortcuts)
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
        FooterButton(symbol: "gearshape", title: "Settings", help: "\(appDisplayName) Settings…") {
          perform(.settings)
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
          // Longer names such as "Center bottom" shrink a little rather than get cut off.
          .minimumScaleFactor(0.8)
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
        ForEach(match.action.sessionSizes, id: \.self) { fraction in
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
      Text(
        match.action.isCenterBand
          ? "Hold the keys and press ← to narrow or → to widen."
          : "Hold the keys and press again to shrink, or the opposite arrow to grow.")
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

/// The update banner: the one-time question about update checks, a newer version with an Update
/// button, progress while updating, or what went wrong.
struct UpdateBannerView: View {
  let banner: UpdateBanner
  let copiedInstallCommand: Bool
  let perform: (UpdateCommand) -> Void

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      icon
        .frame(width: 20, height: 20)
      VStack(alignment: .leading, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text(title)
            .font(.system(size: 12.5, weight: .semibold))
            .fixedSize(horizontal: false, vertical: true)
          Text(detail)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        buttons
      }
      Spacer(minLength: 0)
    }
    .padding(10)
    .background(RoundedRectangle(cornerRadius: 10).fill(panelAccentWash))
  }

  @ViewBuilder private var icon: some View {
    switch banner {
    case .updating:
      ProgressView()
        .scaleEffect(0.6)
    case .failed:
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 15))
        .foregroundColor(.orange)
    default:
      Image(systemName: "arrow.down.circle.fill")
        .font(.system(size: 16))
        .foregroundColor(panelAccent)
    }
  }

  private var title: String {
    switch banner {
    case .ask: return "Check for updates when \(appDisplayName) starts?"
    case .available(let version): return "\(appDisplayName) \(version) is available"
    case .updating(let version): return "Updating to \(appDisplayName) \(version)…"
    case .failed: return "Couldn't update"
    }
  }

  private var detail: String {
    switch banner {
    case .ask:
      return "\(appDisplayName) would fetch one small file from GitHub. Nothing about you is sent. You can change this in Settings."
    case .available:
      return "You have \(LensUtilities.applicationVersion). Updating takes a few seconds and keeps your settings and Accessibility access."
    case .updating:
      return "\(appDisplayName) will restart by itself."
    case .failed(let message):
      return message + " You can update with the install command in Terminal instead."
    }
  }

  @ViewBuilder private var buttons: some View {
    switch banner {
    case .ask:
      HStack(spacing: 6) {
        BannerButton(title: "No Thanks") { perform(.answerCheckQuestion(false)) }
        BannerButton(title: "Check for Updates", isPrimary: true) { perform(.answerCheckQuestion(true)) }
      }
    case .available:
      HStack(spacing: 6) {
        BannerButton(title: "What's New") { perform(.showNotes) }
        BannerButton(title: "Update", isPrimary: true) { perform(.install) }
      }
    case .updating:
      EmptyView()
    case .failed:
      HStack(spacing: 6) {
        BannerButton(title: copiedInstallCommand ? "Copied" : "Copy Install Command") { perform(.copyInstallCommand) }
        BannerButton(title: "OK", isPrimary: true) { perform(.dismissFailure) }
      }
    }
  }
}

private let bannerPrimaryText = adaptiveColor(light: 0xFFFFFF, dark: 0x1A1730)

struct BannerButton: View {
  let title: String
  var isPrimary = false
  let onTap: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: onTap) {
      Text(title)
        .font(.system(size: 11.5, weight: .medium))
        .foregroundColor(isPrimary ? bannerPrimaryText : .primary)
        .padding(.horizontal, 10)
        .frame(minHeight: 24)
        .background(
          RoundedRectangle(cornerRadius: 6)
            .fill(isPrimary ? panelAccent.opacity(isHovered ? 0.85 : 1) : Color.primary.opacity(isHovered ? 0.12 : 0.07))
        )
        .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
    .onHover { isHovered = $0 }
  }
}
