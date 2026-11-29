import CoreServices
import Foundation
import ServiceManagement

/// Adds the app to, or removes it from, the user's login items.
///
/// On macOS 13 and later this goes through `SMAppService`. On macOS 11 and 12 it falls back to the
/// session login items shared file list, which has been deprecated since 10.11 but is the only
/// API there that needs no helper app.
@objc(SpectacleLoginItemHelper)
final class SpectacleLoginItemHelper: NSObject {
  @objc(isLoginItemEnabledForBundle:)
  static func isLoginItemEnabled(for bundle: Bundle) -> Bool {
    if #available(macOS 13.0, *) {
      return SMAppService.mainApp.status == .enabled
    }
    return LegacySessionLoginItems.contains(bundle.bundleURL)
  }

  @objc(enableLoginItemForBundle:)
  static func enableLoginItem(for bundle: Bundle) {
    if #available(macOS 13.0, *) {
      do {
        try SMAppService.mainApp.register()
      } catch {
        NSLog("Unable to register the login item: %@", String(describing: error))
      }
      return
    }
    LegacySessionLoginItems.add(bundle.bundleURL)
  }

  @objc(disableLoginItemForBundle:)
  static func disableLoginItem(for bundle: Bundle) {
    if #available(macOS 13.0, *) {
      do {
        try SMAppService.mainApp.unregister()
      } catch {
        NSLog("Unable to unregister the login item: %@", String(describing: error))
      }
      return
    }
    LegacySessionLoginItems.remove(bundle.bundleURL)
  }
}

/// The session login items list (`LSSharedFileList`), used only before macOS 13.
private enum LegacySessionLoginItems {
  static func contains(_ applicationURL: URL) -> Bool {
    guard let list = makeList() else {
      return false
    }
    return items(in: list).contains { resolvedPath(of: $0) == applicationURL.path }
  }

  static func add(_ applicationURL: URL) {
    guard let list = makeList() else {
      return
    }
    _ = LSSharedFileListInsertItemURL(
      list, kLSSharedFileListItemLast.takeUnretainedValue(), nil, nil, applicationURL as CFURL, nil, nil)?
      .release()
  }

  static func remove(_ applicationURL: URL) {
    guard let list = makeList() else {
      return
    }
    for item in items(in: list) where resolvedPath(of: item) == applicationURL.path {
      LSSharedFileListItemRemove(list, item)
    }
  }

  private static func makeList() -> LSSharedFileList? {
    guard
      let list = LSSharedFileListCreate(nil, kLSSharedFileListSessionLoginItems.takeUnretainedValue(), nil)?
        .takeRetainedValue()
    else {
      NSLog("Unable to create the shared file list.")
      return nil
    }
    return list
  }

  private static func items(in list: LSSharedFileList) -> [LSSharedFileListItem] {
    var seed: UInt32 = 0
    guard let snapshot = LSSharedFileListCopySnapshot(list, &seed)?.takeRetainedValue() else {
      return []
    }
    return (snapshot as NSArray).map { $0 as! LSSharedFileListItem }
  }

  private static func resolvedPath(of item: LSSharedFileListItem) -> String? {
    guard let url = LSSharedFileListItemCopyResolvedURL(item, 0, nil)?.takeRetainedValue() else {
      return nil
    }
    return (url as URL).path
  }
}
