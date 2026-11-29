import AppKit
import SwiftUI

/// The keyboard grid overlay. A shortcut dims the front window's screen and shows a 4 × 3 grid of
/// letter keys; pressing two letters spans the window across the cells between them. Tab switches
/// to a cheat sheet of every shortcut. It takes the keyboard without activating Lens, so the window
/// being placed stays the frontmost one.
final class LensGridOverlay {
  static let shared = LensGridOverlay()

  private let model = GridOverlayModel()
  private var panel: KeyablePanel?
  private var hostingView: NSHostingView<GridOverlayView>?
  private var monitors: [Any] = []
  private var window: SpectacleAccessibilityElement?
  private var screen: NSScreen?
  /// Called after the window moves, with its old and new frames (accessibility coordinates).
  var didMoveWindow: ((SpectacleAccessibilityElement, CGRect, CGRect) -> Void)?

  var isShown: Bool { panel?.isVisible ?? false }

  /// Shows the overlay for the front window, or hides it if it is showing.
  /// - Parameter shortcuts: Each shortcut's display string, keyed by shortcut name.
  func toggle(shortcuts: [String: String]) {
    if isShown {
      close()
      return
    }
    guard let window = SpectacleAccessibilityElement.frontmostWindowElement(), !window.isSheet(),
      !window.isSystemDialog()
    else {
      NSSound.beep()
      return
    }
    let axRect = window.rectOfElement()
    guard !axRect.isNull else {
      NSSound.beep()
      return
    }
    let frame = LensWorkspaces.appKitRect(fromAccessibility: axRect)
    let center = CGPoint(x: frame.midX, y: frame.midY)
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main else {
      return
    }
    self.window = window
    self.screen = screen
    model.appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? "window"
    model.anchor = nil
    model.preview = nil
    model.showsShortcuts = false
    model.currentRegion = WorkspaceLayout.region(of: Rect(frame), in: Rect(screen.visibleFrame))
    model.shortcutRows = ShortcutCatalog.sections.map { section in
      (section.title, section.entries.map { ($0.title, shortcuts[$0.shortcutName]) })
    }
    show(on: screen)
  }

  func close() {
    monitors.forEach(NSEvent.removeMonitor)
    monitors.removeAll()
    panel?.orderOut(nil)
    window = nil
  }

  private func show(on screen: NSScreen) {
    let panel = self.panel ?? makePanel()
    panel.setFrame(screen.frame, display: true)
    panel.orderFrontRegardless()
    panel.makeKey()
    if let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
      guard let self = self, event.window === self.panel else {
        return event
      }
      self.handle(event)
      return nil
    }) {
      monitors.append(monitor)
    }
    // A click anywhere closes it.
    if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
      self?.close()
    }) {
      monitors.append(monitor)
    }
  }

  private func handle(_ event: NSEvent) {
    switch Int(event.keyCode) {
    case 53:  // Escape
      close()
      return
    case 48:  // Tab
      model.showsShortcuts.toggle()
      return
    case 36, 76:  // Return: apply a single chosen cell
      if let anchor = model.anchor {
        apply(GridOverlay.region(from: anchor, to: anchor))
      }
      return
    default:
      break
    }
    guard !model.showsShortcuts, let character = event.charactersIgnoringModifiers?.first,
      let cell = GridOverlay.cell(for: character)
    else {
      NSSound.beep()
      return
    }
    if let anchor = model.anchor {
      model.preview = GridOverlay.region(from: anchor, to: cell)
      // Leave the preview up for a moment so the span is visible, then move the window.
      let region = GridOverlay.region(from: anchor, to: cell)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
        self?.apply(region)
      }
    } else {
      model.anchor = cell
      model.preview = GridOverlay.region(from: cell, to: cell)
    }
  }

  private func apply(_ region: Rect) {
    guard let window = window, let screen = screen else {
      close()
      return
    }
    let oldRect = window.rectOfElement()
    let frame = GridOverlay.frame(for: region, in: Rect(screen.visibleFrame), gap: LayoutSettings.gap)
    let newRect = LensWorkspaces.accessibilityRect(fromAppKit: CGRect(frame))
    window.setRectOfElement(newRect)
    close()
    didMoveWindow?(window, oldRect, newRect)
    SpectacleSnapHUD.shared.showMessage("Placed on the grid", detail: nil, region: region)
  }

  private func makePanel() -> KeyablePanel {
    let panel = KeyablePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.level = .popUpMenu
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.becomesKeyOnlyIfNeeded = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    let hostingView = NSHostingView(rootView: GridOverlayView(model: model))
    panel.contentView = hostingView
    self.hostingView = hostingView
    self.panel = panel
    return panel
  }
}

final class GridOverlayModel: ObservableObject {
  @Published var appName = ""
  @Published var anchor: GridOverlay.Cell?
  @Published var preview: Rect?
  @Published var currentRegion: Rect?
  @Published var showsShortcuts = false
  @Published var shortcutRows: [(String, [(String, String?)])] = []
}

private let gridAccent = adaptiveColor(light: 0x148F73, dark: 0x5FD6B6)

struct GridOverlayView: View {
  @ObservedObject var model: GridOverlayModel

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        Color.black.opacity(0.35)
        card
          .frame(width: geometry.size.width * 0.7, height: min(geometry.size.width * 0.7 / 1.6, geometry.size.height * 0.85))
      }
    }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(model.showsShortcuts ? "\(appDisplayName) shortcuts" : "Place \(model.appName)")
          .font(.system(size: 17, weight: .bold))
        if !model.showsShortcuts, let anchor = model.anchor, let preview = model.preview {
          Text(label(anchor: anchor, preview: preview))
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(gridAccent)
        }
        Spacer()
        Text(model.showsShortcuts ? "Tab: grid" : "Tab: shortcuts")
          .font(.system(size: 11.5, weight: .medium))
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.08)))
      }
      if model.showsShortcuts {
        shortcuts
      } else {
        grid
      }
      Text(model.showsShortcuts
        ? "Tab goes back to the grid · Esc closes"
        : "Press two keys to span the window across them · one key and Return for a single cell · Esc cancels")
        .font(.system(size: 11.5))
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity)
    }
    .padding(22)
    .background(
      VisualEffectBackground()
        .clipShape(RoundedRectangle(cornerRadius: 16))
    )
    .shadow(color: Color.black.opacity(0.3), radius: 30, y: 10)
  }

  private func label(anchor: GridOverlay.Cell, preview: Rect) -> String {
    let columns = Int((preview.width * Double(GridOverlay.columnCount)).rounded())
    let rows = Int((preview.height * Double(GridOverlay.rowCount)).rounded())
    return "\(columns) × \(rows) · \(Int((preview.width * 100).rounded()))% wide · \(Int((preview.height * 100).rounded()))% tall"
  }

  private var grid: some View {
    GeometryReader { geometry in
      let gap: CGFloat = 6
      let cellWidth = (geometry.size.width - gap * CGFloat(GridOverlay.columnCount - 1)) / CGFloat(GridOverlay.columnCount)
      let cellHeight = (geometry.size.height - gap * CGFloat(GridOverlay.rowCount - 1)) / CGFloat(GridOverlay.rowCount)
      ZStack(alignment: .topLeading) {
        ForEach(0..<GridOverlay.rowCount, id: \.self) { row in
          ForEach(0..<GridOverlay.columnCount, id: \.self) { column in
            let cell = GridOverlay.Cell(column: column, row: row)
            let isAnchor = model.anchor == cell
            RoundedRectangle(cornerRadius: 8)
              .fill(isAnchor ? gridAccent.opacity(0.3) : Color.primary.opacity(0.06))
              .overlay(
                Text(String(GridOverlay.letter(for: cell)))
                  .font(.system(size: 24, weight: .semibold))
                  .foregroundColor(isAnchor ? gridAccent : .secondary))
              .frame(width: cellWidth, height: cellHeight)
              .offset(x: CGFloat(column) * (cellWidth + gap), y: CGFloat(row) * (cellHeight + gap))
          }
        }
        if let current = model.currentRegion {
          RoundedRectangle(cornerRadius: 8)
            .strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .frame(width: geometry.size.width * CGFloat(current.width), height: geometry.size.height * CGFloat(current.height))
            .offset(x: geometry.size.width * CGFloat(current.x), y: geometry.size.height * CGFloat(current.y))
        }
        if let preview = model.preview {
          RoundedRectangle(cornerRadius: 8)
            .fill(gridAccent.opacity(0.18))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(gridAccent, lineWidth: 2))
            .frame(width: geometry.size.width * CGFloat(preview.width), height: geometry.size.height * CGFloat(preview.height))
            .offset(x: geometry.size.width * CGFloat(preview.x), y: geometry.size.height * CGFloat(preview.y))
        }
      }
    }
  }

  private var shortcuts: some View {
    ScrollView {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24, alignment: .top), count: 3), alignment: .leading, spacing: 18) {
        ForEach(Array(model.shortcutRows.enumerated()), id: \.offset) { _, section in
          VStack(alignment: .leading, spacing: 4) {
            Text(section.0.uppercased())
              .font(.system(size: 10.5, weight: .semibold))
              .foregroundColor(.secondary)
            ForEach(Array(section.1.enumerated()), id: \.offset) { _, row in
              HStack {
                Text(row.0)
                  .font(.system(size: 12.5))
                  .lineLimit(1)
                Spacer()
                Text(row.1 ?? "–")
                  .font(.system(size: 11.5, weight: .medium))
                  .foregroundColor(row.1 == nil ? .secondary : .primary)
                  .padding(.horizontal, 6)
                  .padding(.vertical, 2)
                  .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
              }
            }
          }
        }
      }
    }
  }
}

/// The HUD-style blurred background.
struct VisualEffectBackground: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .hudWindow
    view.blendingMode = .behindWindow
    view.state = .active
    return view
  }

  func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
