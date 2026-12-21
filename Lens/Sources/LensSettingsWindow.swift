import AppKit
import SwiftUI

/// What the settings window needs from its controller: the shortcut recorders, the shortcut
/// labels, and the settings that still live there.
@objc(LensSettingsDataSource)
public protocol LensSettingsDataSource: AnyObject {
  /// The shortcut recorder view for a stored shortcut name, such as "MoveToLeftHalf".
  @objc(settingsShortcutRecorderForShortcutName:)
  func settingsShortcutRecorder(forShortcutName shortcutName: String) -> NSView
  /// The shortcut's display string, such as "⌥⌘←", or nil if it has none.
  @objc(settingsShortcutDisplayStringForShortcutName:)
  func settingsShortcutDisplayString(forShortcutName shortcutName: String) -> String?
  /// Asks for confirmation, then restores every default shortcut.
  @objc(settingsRestoreDefaultShortcuts)
  func settingsRestoreDefaultShortcuts()
  @objc(settingsIsLoginItemEnabled)
  func settingsIsLoginItemEnabled() -> Bool
  @objc(settingsSetLoginItemEnabled:)
  func settingsSetLoginItemEnabled(_ enabled: Bool)
  @objc(settingsIsStatusItemEnabled)
  func settingsIsStatusItemEnabled() -> Bool
  /// Shows or hides the menu bar icon. Hiding it may ask for confirmation first, so callers read
  /// `settingsIsStatusItemEnabled` again afterwards.
  @objc(settingsSetStatusItemEnabled:)
  func settingsSetStatusItemEnabled(_ enabled: Bool)
}

/// The settings window: a Layouts tab with a card for every shortcut and an inspector to change
/// it, and a General tab for launch, menu bar, appearance and HUD options.
@objc(LensSettingsWindowController)
public final class LensSettingsWindowController: NSObject {
  @objc public let window: NSWindow
  private let model: SettingsModel

  @objc(initWithDataSource:)
  public init(dataSource: LensSettingsDataSource) {
    model = SettingsModel(dataSource: dataSource)
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 880, height: 580),
      styleMask: [.titled, .closable, .miniaturizable],
      backing: .buffered,
      defer: true
    )
    super.init()
    window.title = "\(appDisplayName) Settings"
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: SettingsView(model: model))
    window.center()
    window.setFrameAutosaveName("LensSettingsWindow")
    model.reload()
  }

  /// Switches the window to `tab`.
  func select(_ tab: SettingsModel.Tab) {
    model.tab = tab
  }

  /// Reads shortcuts and settings again, after they change elsewhere.
  @objc public func reload() {
    model.reload()
  }
}

/// The app's name in the new interface. One place to change when the app is renamed.
let appDisplayName = "Lens"

final class SettingsModel: ObservableObject {
  enum Tab: Hashable {
    case layouts
    case workspaces
    case general
  }

  weak var dataSource: LensSettingsDataSource?

  @Published var tab: Tab = .layouts
  @Published var selectedShortcutName = ShortcutCatalog.entries[0].shortcutName
  @Published private(set) var displayStrings: [String: String] = [:]
  @Published private(set) var isLoginItemEnabled = false
  @Published private(set) var isStatusItemEnabled = true
  @Published private(set) var appearance = AppearancePreference.system
  @Published private(set) var isSnapHUDEnabled = true
  @Published private(set) var keyboardStyle = KeyboardStyle.current
  private var keyboardObserver: NSObjectProtocol?

  @Published private(set) var workspaces: [Workspace?] = LensWorkspaces.shared.slots
  private var workspacesObserver: NSObjectProtocol?

  @Published private(set) var checksForUpdates = LensUpdater.shared.checksAtStartup
  @Published private(set) var updateState = LensUpdater.shared.state
  @Published private(set) var lastUpdateCheck = LensUpdater.shared.lastCheck
  private var updaterObserver: NSObjectProtocol?

  var checksForUpdatesBinding: Binding<Bool> {
    Binding(get: { self.checksForUpdates }, set: { enabled in
      LensUpdater.shared.checksAtStartup = enabled
    })
  }

  private func reloadUpdater() {
    let updater = LensUpdater.shared
    checksForUpdates = updater.checksAtStartup
    updateState = updater.state
    lastUpdateCheck = updater.lastCheck
  }

  func workspaceName(_ slot: Int) -> String {
    LensWorkspaces.shared.name(slot: slot)
  }

  func renameWorkspace(_ slot: Int, to name: String) {
    LensWorkspaces.shared.rename(slot: slot, to: name)
  }

  func saveWorkspace(_ slot: Int) {
    LensWorkspaces.shared.save(slot: slot)
  }

  func restoreWorkspace(_ slot: Int) {
    LensWorkspaces.shared.restore(slot: slot)
  }

  func clearWorkspace(_ slot: Int) {
    LensWorkspaces.shared.clear(slot: slot)
  }

  init(dataSource: LensSettingsDataSource) {
    self.dataSource = dataSource
    workspacesObserver = NotificationCenter.default.addObserver(
      forName: LensWorkspaces.changedNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.workspaces = LensWorkspaces.shared.slots
    }
    updaterObserver = NotificationCenter.default.addObserver(
      forName: LensUpdater.changedNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.reloadUpdater()
    }
    keyboardObserver = NotificationCenter.default.addObserver(
      forName: Notification.Name(KeyboardStyle.changedNotificationName), object: nil, queue: .main
    ) { [weak self] _ in
      self?.reload()
    }
  }

  var keyboardStyleBinding: Binding<KeyboardStyle> {
    Binding(get: { self.keyboardStyle }, set: { style in
      KeyboardStyle.current = style
      self.reload()
    })
  }

  func reload() {
    var strings: [String: String] = [:]
    keyboardStyle = KeyboardStyle.current
    for entry in ShortcutCatalog.entries {
      strings[entry.shortcutName] = dataSource?.settingsShortcutDisplayString(forShortcutName: entry.shortcutName)
        .map { keyboardStyle.format($0) }
    }
    displayStrings = strings
    isLoginItemEnabled = dataSource?.settingsIsLoginItemEnabled() ?? false
    isStatusItemEnabled = dataSource?.settingsIsStatusItemEnabled() ?? true
    appearance = LensAppearance.shared.preference
    isSnapHUDEnabled = LensSnapHUD.isEnabled
    resizeSizes = StoredResizeSizes.current
    gap = LayoutSettings.gap
    customRegions = LayoutSettings.customRegions
    reloadUpdater()
  }

  @Published private(set) var gap = LayoutSettings.gap
  @Published private(set) var customRegions = LayoutSettings.customRegions

  var gapBinding: Binding<Double> {
    Binding(get: { self.gap }, set: { gap in
      LayoutSettings.gap = gap
      self.gap = LayoutSettings.gap
    })
  }

  enum RegionEdge {
    case left, top, width, height
  }

  /// One edge of a custom layout's region, in whole percent.
  func customRegionBinding(_ index: Int, _ edge: RegionEdge) -> Binding<Double> {
    Binding(get: {
      guard self.customRegions.indices.contains(index) else { return 0 }
      let region = self.customRegions[index]
      let share: Double
      switch edge {
      case .left: share = region.x
      case .top: share = region.y
      case .width: share = region.width
      case .height: share = region.height
      }
      return (share * 100).rounded()
    }, set: { percent in
      var regions = self.customRegions
      guard regions.indices.contains(index) else { return }
      let share = percent / 100
      switch edge {
      case .left: regions[index].x = share
      case .top: regions[index].y = share
      case .width: regions[index].width = share
      case .height: regions[index].height = share
      }
      regions[index] = CustomLayouts.clamped(regions[index])
      LayoutSettings.customRegions = regions
      self.customRegions = LayoutSettings.customRegions
    })
  }

  func resetCustomRegion(_ index: Int) {
    var regions = customRegions
    guard regions.indices.contains(index) else { return }
    regions[index] = CustomLayouts.defaultRegions[index]
    LayoutSettings.customRegions = regions
    customRegions = LayoutSettings.customRegions
  }

  var selectedEntry: ShortcutCatalog.Entry {
    ShortcutCatalog.entry(named: selectedShortcutName) ?? ShortcutCatalog.entries[0]
  }

  func recorder(for shortcutName: String) -> NSView {
    dataSource?.settingsShortcutRecorder(forShortcutName: shortcutName) ?? NSView()
  }

  var loginItemBinding: Binding<Bool> {
    Binding(get: { self.isLoginItemEnabled }, set: { enabled in
      self.dataSource?.settingsSetLoginItemEnabled(enabled)
      self.reload()
    })
  }

  var statusItemBinding: Binding<Bool> {
    Binding(get: { self.isStatusItemEnabled }, set: { enabled in
      self.dataSource?.settingsSetStatusItemEnabled(enabled)
      self.reload()
    })
  }

  var appearanceBinding: Binding<AppearancePreference> {
    Binding(get: { self.appearance }, set: { preference in
      LensAppearance.shared.preference = preference
      self.reload()
    })
  }

  var snapHUDBinding: Binding<Bool> {
    Binding(get: { self.isSnapHUDEnabled }, set: { enabled in
      LensSnapHUD.isEnabled = enabled
      self.reload()
    })
  }

  @Published private(set) var resizeSizes = StoredResizeSizes.current

  func sizeBinding(_ fraction: Fraction) -> Binding<Bool> {
    Binding(get: { self.resizeSizes.contains(fraction) }, set: { enabled in
      var sizes = self.resizeSizes.filter { $0 != fraction }
      if enabled {
        sizes.append(fraction)
      }
      StoredResizeSizes.current = sizes
      self.reload()
    })
  }

  /// The width Center Top and Center Bottom start at.
  var centerStartWidthBinding: Binding<CenterBandStartWidth> {
    Binding(get: { StoredCenterBandWidth.startWidth }, set: { choice in
      StoredCenterBandWidth.startWidth = choice
      self.objectWillChange.send()
    })
  }

  func restoreDefaults() {
    dataSource?.settingsRestoreDefaultShortcuts()
    reload()
  }
}

struct SettingsView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    VStack(spacing: 0) {
      Picker("", selection: $model.tab) {
        Text("Layouts").tag(SettingsModel.Tab.layouts)
        Text("Workspaces").tag(SettingsModel.Tab.workspaces)
        Text("General").tag(SettingsModel.Tab.general)
      }
      .pickerStyle(SegmentedPickerStyle())
      .labelsHidden()
      .frame(width: 340)
      .padding(.vertical, 12)

      Divider()

      switch model.tab {
      case .layouts:
        HStack(spacing: 0) {
          ShortcutGrid(model: model)
          Divider()
          ShortcutInspector(model: model)
            .frame(width: 290)
        }
      case .workspaces:
        WorkspacesSettings(model: model)
      case .general:
        GeneralSettings(model: model)
      }
    }
    .frame(minWidth: 880, minHeight: 580)
  }
}

struct ShortcutGrid: View {
  @ObservedObject var model: SettingsModel
  private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        ForEach(ShortcutCatalog.sections, id: \.title) { section in
          VStack(alignment: .leading, spacing: 8) {
            Text(section.title)
              .font(.system(size: 11, weight: .semibold))
              .foregroundColor(.secondary)
            LazyVGrid(columns: columns, spacing: 12) {
              ForEach(section.entries, id: \.shortcutName) { entry in
                ShortcutCard(
                  entry: entry,
                  shortcut: model.displayStrings[entry.shortcutName],
                  isSelected: entry.shortcutName == model.selectedShortcutName
                ) {
                  model.selectedShortcutName = entry.shortcutName
                }
              }
            }
          }
        }
      }
      .padding(20)
    }
  }
}

struct ShortcutIcon: View {
  let entry: ShortcutCatalog.Entry
  let isHighlighted: Bool

  var body: some View {
    if let action = entry.action {
      TileIcon(action: action, isCurrent: isHighlighted)
    } else {
      ZStack {
        RoundedRectangle(cornerRadius: 4)
          .strokeBorder(Color.secondary.opacity(isHighlighted ? 0.9 : 0.5), lineWidth: 1.25)
        if let symbol = commandSymbol(entry.shortcutName) {
          Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(isHighlighted ? panelAccent : .secondary)
        } else {
          Text(entry.shortcutName == "UndoLastMove" ? "↶" : "↷")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(isHighlighted ? panelAccent : .secondary)
        }
      }
    }
  }
}

struct ShortcutCard: View {
  let entry: ShortcutCatalog.Entry
  let shortcut: String?
  let isSelected: Bool
  let onSelect: () -> Void

  var body: some View {
    Button(action: onSelect) {
      VStack(alignment: .leading, spacing: 8) {
        ShortcutIcon(entry: entry, isHighlighted: isSelected)
          .frame(width: 48, height: 32)
        Text(entry.title)
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundColor(.primary)
          .lineLimit(1)
        ShortcutChip(text: shortcut)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(12)
      .background(
        RoundedRectangle(cornerRadius: 10)
          .fill(isSelected ? panelAccentWash : Color.primary.opacity(0.04))
      )
      .overlay(
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(isSelected ? panelAccent : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.5 : 1)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle())
  }
}

struct ShortcutChip: View {
  let text: String?

  var body: some View {
    Text(text ?? "None")
      .font(.system(size: 11.5, weight: .medium))
      .foregroundColor(text == nil ? .secondary : .primary)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .padding(.horizontal, 7)
      .padding(.vertical, 3)
      .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
  }
}

struct ShortcutInspector: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    let entry = model.selectedEntry
    VStack(alignment: .leading, spacing: 16) {
      Text(entry.title)
        .font(.system(size: 17, weight: .bold))
      ShortcutIcon(entry: entry, isHighlighted: true)
        .frame(width: 150, height: 100)
        .frame(maxWidth: .infinity)
      VStack(alignment: .leading, spacing: 6) {
        Text("Shortcut")
          .font(.system(size: 11, weight: .semibold))
          .foregroundColor(.secondary)
        RecorderHost(view: model.recorder(for: entry.shortcutName))
          .id(entry.shortcutName)
          .frame(width: 200, height: 24)
        Text("Click to change. Click × to clear.")
          .font(.system(size: 11))
          .foregroundColor(.secondary)
      }
      if let index = entry.action?.customIndex {
        CustomRegionEditor(model: model, index: index)
      }
      if let action = entry.action, action.resizeMirror != nil {
        VStack(alignment: .leading, spacing: 6) {
          Text("Press again for")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
          ForEach(ResizeSession.sizes, id: \.self) { fraction in
            Toggle(isOn: model.sizeBinding(fraction)) {
              HStack(spacing: 8) {
                Text(fraction.glyph)
                  .font(.system(size: 13, weight: .semibold))
                  .frame(width: 18)
                Text(sizeName(fraction))
              }
            }
            .disabled(fraction == .oneHalf)
          }
          Text("Halves and corners start at ½. Keep the keys held and press again to shrink, or press the opposite side to grow. Applies to every half and corner.")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      if let action = entry.action, action.isCenterBand {
        VStack(alignment: .leading, spacing: 6) {
          Text("Starting width")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
          Picker("", selection: model.centerStartWidthBinding) {
            ForEach(CenterBandStartWidth.allCases, id: \.self) { choice in
              Text(choice.title).tag(choice)
            }
          }
          .labelsHidden()
          .frame(width: 200)
          Text("Keep the keys held and press ← to narrow or → to widen, through ⅓, ½, ⅔, ¾ and full width. Press ↑ or ↓ to switch between top and bottom. Applies to Center Top and Center Bottom.")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer()
    }
    .padding(20)
  }
}

private func sizeName(_ fraction: Fraction) -> String {
  switch fraction.storedValue {
  case "1/4": return "One quarter"
  case "1/3": return "One third"
  case "1/2": return "Half (always on)"
  case "2/3": return "Two thirds"
  case "3/4": return "Three quarters"
  default: return fraction.storedValue
  }
}

/// Hosts an existing AppKit view, such as a shortcut recorder, in SwiftUI.
struct RecorderHost: NSViewRepresentable {
  let view: NSView

  func makeNSView(context: Context) -> NSView {
    view
  }

  func updateNSView(_ nsView: NSView, context: Context) {}
}

struct GeneralSettings: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      SettingsGroup(title: "Startup") {
        Toggle("Launch \(appDisplayName) at login", isOn: model.loginItemBinding)
        Toggle("Show icon in the menu bar", isOn: model.statusItemBinding)
        Toggle("Check for updates when \(appDisplayName) starts", isOn: model.checksForUpdatesBinding)
          .help("Fetches one small file from Lens's GitHub releases each time Lens starts. Nothing about you is sent.")
      }
      SettingsGroup(title: "Look") {
        HStack {
          Text("Appearance")
          Picker("", selection: model.appearanceBinding) {
            ForEach(AppearancePreference.allCases, id: \.self) { preference in
              Text(preference.title).tag(preference)
            }
          }
          .pickerStyle(SegmentedPickerStyle())
          .labelsHidden()
          .frame(width: 300)
        }
        Toggle("Show the snap HUD after each move", isOn: model.snapHUDBinding)
        HStack {
          Text("Keyboard")
          Picker("", selection: model.keyboardStyleBinding) {
            ForEach(KeyboardStyle.allCases, id: \.self) { style in
              Text(style.title).tag(style)
            }
          }
          .pickerStyle(SegmentedPickerStyle())
          .labelsHidden()
          .frame(width: 300)
        }
        Text("Changes how shortcuts are written: ⌃ ⌥ ⌘ on a Mac keyboard, Ctrl, Alt and Win on a PC keyboard.")
          .font(.system(size: 11))
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      SettingsGroup(title: "Windows") {
        HStack {
          Text("Gap between windows")
          Slider(value: model.gapBinding, in: 0...WindowGap.maximum, step: 2)
            .frame(width: 220)
          Text(model.gap == 0 ? "None" : "\(Int(model.gap)) pt")
            .font(.system(size: 12).monospacedDigit())
            .foregroundColor(.secondary)
            .frame(width: 44, alignment: .leading)
        }
        Text("Space around snapped windows and between them. Center, Larger, Smaller and display moves keep the window's size.")
          .font(.system(size: 11))
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      SettingsGroup(title: "Updates and help") {
        HStack(spacing: 8) {
          UpdateButton(state: model.updateState)
          Button("Show Welcome Tour") {
            NotificationCenter.default.post(
              name: Notification.Name(LensOnboardingWindowController.showNotificationName), object: nil)
          }
          Button("Restore Default Shortcuts…") {
            model.restoreDefaults()
          }
        }
        Text(updateStatusText)
          .font(.system(size: 11))
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      Text("\(appDisplayName) is released under the MIT License.")
        .font(.system(size: 11))
        .foregroundColor(.secondary)
    }
    .padding(28)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

extension GeneralSettings {
  /// The line under the update button.
  var updateStatusText: String {
    let version = LensUtilities.applicationVersion
    switch model.updateState {
    case .checking:
      return "Checking for updates…"
    case .available(let release):
      return "\(appDisplayName) \(release.version) is available. You have \(version)."
    case .updating(let release):
      return "Updating to \(release.version). \(appDisplayName) will restart by itself."
    case .failed(let message):
      return message + " To update by hand, run the install command from the README in Terminal."
    case .idle:
      switch model.lastUpdateCheck {
      case .upToDate: return "You have the latest version, \(version)."
      case .failed: return "Couldn't reach GitHub to check for updates. You have \(version)."
      case .never: return "You have \(appDisplayName) \(version)."
      }
    }
  }
}

/// "Check for Updates", or "Update to 0.4.0" once a newer version has been found.
struct UpdateButton: View {
  let state: LensUpdater.State

  var body: some View {
    switch state {
    case .available(let release):
      Button("Update to \(release.version)") {
        LensUpdater.shared.install(release)
      }
    case .checking, .updating:
      Button("Check for Updates") {}
        .disabled(true)
    case .idle, .failed:
      Button("Check for Updates") {
        LensUpdater.shared.dismissFailure()
        LensUpdater.shared.check()
      }
    }
  }
}

struct SettingsGroup<Content: View>: View {
  let title: String
  @ViewBuilder let content: () -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.secondary)
      VStack(alignment: .leading, spacing: 8, content: content)
    }
  }
}

/// Left, top, width and height steppers for one custom layout, with a live picture of it.
struct CustomRegionEditor: View {
  @ObservedObject var model: SettingsModel
  let index: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Size and place, in % of the screen")
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.secondary)
      row("Left", .left)
      row("Top", .top)
      row("Width", .width)
      row("Height", .height)
      Button("Reset to default") {
        model.resetCustomRegion(index)
      }
      .padding(.top, 2)
    }
  }

  private func row(_ title: String, _ edge: SettingsModel.RegionEdge) -> some View {
    let binding = model.customRegionBinding(index, edge)
    return HStack {
      Text(title)
        .frame(width: 50, alignment: .leading)
      Stepper(value: binding, in: 0...100, step: 5) {
        Text("\(Int(binding.wrappedValue))%")
          .font(.system(size: 12).monospacedDigit())
          .frame(width: 44, alignment: .trailing)
      }
    }
  }
}

/// The SF Symbol for a command shortcut's card, or nil for undo and redo, which draw arrows.
func commandSymbol(_ shortcutName: String) -> String? {
  switch shortcutName {
  case "ShowLayoutPanel": return "menubar.rectangle"
  default:
    if shortcutName.hasPrefix("RestoreWorkspace") { return "rectangle.3.group" }
    if shortcutName.hasPrefix("SaveWorkspace") { return "square.and.arrow.down" }
    if shortcutName == "ShowGridOverlay" { return "square.grid.3x2" }
    if shortcutName.hasPrefix("Focus") { return "scope" }
    return nil
  }
}

/// The Workspaces tab: three saved window arrangements, each with a name, a picture of where its
/// windows go, and buttons to save, restore and clear it.
struct WorkspacesSettings: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text("A workspace remembers where your windows are. Save one, then bring every window back with its shortcut, for example after plugging in a display. Windows of apps that aren't open are skipped.")
          .font(.system(size: 12))
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        ForEach(0..<WorkspaceLayout.slotCount, id: \.self) { slot in
          WorkspaceRow(model: model, slot: slot)
        }
      }
      .padding(24)
    }
  }
}

struct WorkspaceRow: View {
  @ObservedObject var model: SettingsModel
  let slot: Int
  @State private var name = ""

  private var workspace: Workspace? {
    model.workspaces[safe: slot] ?? nil
  }

  private var isEmpty: Bool {
    workspace?.windows.isEmpty ?? true
  }

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      WorkspaceThumbnail(workspace: workspace)
        .frame(width: 176, height: 99)
      VStack(alignment: .leading, spacing: 6) {
        TextField("Name", text: $name, onCommit: { model.renameWorkspace(slot, to: name) })
          .textFieldStyle(RoundedBorderTextFieldStyle())
          .frame(width: 220)
        Text(workspace?.summary ?? "Empty")
          .font(.system(size: 12))
          .foregroundColor(.secondary)
        if let apps = workspace?.appNames, !apps.isEmpty {
          Text(apps.joined(separator: ", "))
            .font(.system(size: 11.5))
            .foregroundColor(.secondary)
            .lineLimit(2)
        }
        HStack(spacing: 6) {
          Text("Restore")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
          ShortcutChip(text: model.displayStrings["RestoreWorkspace\(slot + 1)"])
          Text("Save")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .padding(.leading, 6)
          ShortcutChip(text: model.displayStrings["SaveWorkspace\(slot + 1)"])
        }
      }
      Spacer()
      VStack(alignment: .trailing, spacing: 6) {
        Button("Save Current Windows") {
          model.renameWorkspace(slot, to: name)
          model.saveWorkspace(slot)
        }
        Button("Restore") {
          model.restoreWorkspace(slot)
        }
        .disabled(isEmpty)
        Button("Clear") {
          model.clearWorkspace(slot)
          name = model.workspaceName(slot)
        }
        .disabled(workspace == nil)
      }
    }
    .padding(14)
    .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    .onAppear { name = model.workspaceName(slot) }
  }
}

/// Each display in the workspace as an outline, with its windows drawn where they go.
struct WorkspaceThumbnail: View {
  let workspace: Workspace?

  var body: some View {
    let windows = workspace?.windows ?? []
    let displayIDs = windows.reduce(into: [String]()) { ids, window in
      if !ids.contains(window.displayID) { ids.append(window.displayID) }
    }
    HStack(spacing: 4) {
      if displayIDs.isEmpty {
        RoundedRectangle(cornerRadius: 5)
          .strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4]))
          .overlay(Text("Empty").font(.system(size: 11)).foregroundColor(.secondary))
      }
      ForEach(displayIDs, id: \.self) { displayID in
        GeometryReader { geometry in
          ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5)
              .strokeBorder(Color.secondary.opacity(0.6), lineWidth: 1.25)
            ForEach(Array(windows.enumerated()).filter { $0.element.displayID == displayID }, id: \.offset) { _, window in
              RoundedRectangle(cornerRadius: 2)
                .fill(Color.primary.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.secondary.opacity(0.7), lineWidth: 0.75))
                .overlay(
                  Text(window.appName)
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .padding(2),
                  alignment: .topLeading)
                .frame(
                  width: max(4, (geometry.size.width - 6) * CGFloat(window.region.width)),
                  height: max(4, (geometry.size.height - 6) * CGFloat(window.region.height)))
                .offset(
                  x: 3 + (geometry.size.width - 6) * CGFloat(window.region.x),
                  y: 3 + (geometry.size.height - 6) * CGFloat(window.region.y))
            }
          }
        }
      }
    }
  }
}
