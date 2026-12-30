import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock item presentation cache")
struct DockItemPresentationCacheTests {
  private func item(
    kind: DockItemKind = .application,
    path: String = "/Applications/Safari.app",
    label: String? = nil,
    folderOptions: FolderStackOptions? = nil,
    smartStackSource: SmartStackSource? = nil,
    customIconData: Data? = nil
  ) -> DockItem {
    DockItem(
      kind: kind,
      path: path,
      label: label,
      folderOptions: folderOptions,
      smartStackSource: smartStackSource,
      customIconData: customIconData
    )
  }

  @Test("Identical items produce the same cache key")
  func identicalItemsShareKey() {
    let first = DockItemPresentation.key(for: item())
    let second = DockItemPresentation.key(for: item())
    #expect(first == second)
  }

  @Test("Render keys ignore item identity")
  func renderKeysIgnoreIdentity() {
    let first = DockItem(
      id: UUID(),
      kind: .application,
      path: "/Applications/Safari.app",
      label: "Safari"
    )
    let second = DockItem(
      id: UUID(),
      kind: .application,
      path: "/Applications/Safari.app",
      label: "Safari"
    )

    #expect(first.renderKey == second.renderKey)
    #expect(DockItemPresentation.key(for: first) == DockItemPresentation.key(for: second))
  }

  @Test("Every presentation input is part of the cache key")
  func presentationInputsChangeKey() {
    let base = item()
    let baseKey = DockItemPresentation.key(for: base)

    #expect(DockItemPresentation.key(for: item(path: "/Applications/Notes.app")) != baseKey)
    #expect(DockItemPresentation.key(for: item(label: "Browsing")) != baseKey)
    #expect(DockItemPresentation.key(for: item(kind: .folder)) != baseKey)
    let folder = item(kind: .folder, path: "/Users/example/Documents")
    #expect(
      DockItemPresentation.key(
        for: item(
          kind: .folder,
          path: "/Users/example/Documents",
          folderOptions: FolderStackOptions(presentation: .grid)
        )
      ) != DockItemPresentation.key(for: folder)
    )
    #expect(
      DockItemPresentation.key(for: item(smartStackSource: .downloads)) != baseKey
    )
    #expect(
      DockItemPresentation.key(for: item(customIconData: Data([0x01, 0x02]))) != baseKey
    )
  }

  @Test("Repeated resolves hit the cache instead of re-reading the item")
  func repeatedResolvesAreCached() {
    let subject = item(kind: .separator, path: "", label: "Cached")
    DockItemPresentation.invalidateCache()
    let before = DockItemPresentation.uncachedResolveCount

    _ = DockItemPresentation.resolve(subject)
    _ = DockItemPresentation.resolve(subject)
    _ = DockItemPresentation.resolve(subject)

    #expect(DockItemPresentation.uncachedResolveCount == before + 1)
  }

  @Test("Invalidating the cache forces the next resolve to run again")
  func invalidationExpiresEntries() {
    let subject = item(kind: .separator, path: "", label: "Invalidated")
    _ = DockItemPresentation.resolve(subject)
    let before = DockItemPresentation.uncachedResolveCount

    DockItemPresentation.invalidateCache()
    _ = DockItemPresentation.resolve(subject)

    #expect(DockItemPresentation.uncachedResolveCount == before + 1)
  }

  @Test("Trash presentation keys follow the live trash state")
  func trashKeyTracksTrashState() {
    let trash = item(kind: .trash, path: "")
    let key = DockItemPresentation.key(for: trash)
    #expect(key.trashIsEmpty == TrashMonitor.shared.isEmpty)
    #expect(DockItemPresentation.key(for: trash) == key)
  }

  @Test("Only application items resolve a bundle identifier")
  func bundleIdentifierIsMemoizedPerApplication() {
    #expect(item(kind: .folder, path: "/tmp").resolvedBundleID == nil)
    #expect(item(kind: .separator, path: "").resolvedBundleID == nil)

    let appPath = Bundle.main.bundleURL.path
    let resolved = AppInfo.resolveBundleID(from: appPath)
    #expect(item(path: appPath).resolvedBundleID == resolved)
    #expect(item(path: appPath).resolvedBundleID == resolved)
  }

  @Test("Hermes launcher resolves to its runtime without aliasing unrelated apps")
  func setupLauncherBundleIdentifier() {
    #expect(
      AppInfo.launchTargetBundleID(from: "com.nousresearch.hermes.setup")
        == "com.nousresearch.hermes"
    )
    #expect(
      AppInfo.launchTargetBundleID(from: "com.example.application")
        == "com.example.application"
    )
    #expect(
      AppInfo.launchTargetBundleID(from: "com.example.application.setup")
        == "com.example.application.setup"
    )
  }
}
