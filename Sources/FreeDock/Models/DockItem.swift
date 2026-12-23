import Foundation
import UniformTypeIdentifiers

enum DockItemKind: String, Codable, Equatable, Hashable, Sendable {
  case application
  case document
  case folder
  case separator
  case trash
}

enum SmartStackSource: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
  case recentFiles
  case downloads

  var defaultLabel: String {
    switch self {
    case .recentFiles: return "Recent Files"
    case .downloads: return "Downloads"
    }
  }

  var defaultOptions: FolderStackOptions {
    switch self {
    case .recentFiles:
      return FolderStackOptions(
        presentation: .list,
        sortOrder: .recentlyOpened
      )
    case .downloads:
      return FolderStackOptions(
        presentation: .automatic,
        sortOrder: .dateModified
      )
    }
  }
}

struct FolderStackOptions: Codable, Equatable, Hashable, Sendable {
  enum Presentation: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case automatic
    case grid
    case list
  }

  enum SortOrder: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case name
    case dateModified
    case kind
    case recentlyOpened
  }

  var presentation: Presentation
  var sortOrder: SortOrder
  var showHiddenFiles: Bool

  init(
    presentation: Presentation = .automatic,
    sortOrder: SortOrder = .name,
    showHiddenFiles: Bool = false
  ) {
    self.presentation = presentation
    self.sortOrder = sortOrder
    self.showHiddenFiles = showHiddenFiles
  }

  private enum CodingKeys: String, CodingKey {
    case presentation
    case sortOrder
    case showHiddenFiles
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    presentation =
      (try? container.decode(Presentation.self, forKey: .presentation))
      ?? .automatic
    sortOrder =
      (try? container.decode(SortOrder.self, forKey: .sortOrder))
      ?? .name
    showHiddenFiles =
      (try? container.decode(Bool.self, forKey: .showHiddenFiles))
      ?? false
  }
}

struct DockItem: Codable, Identifiable, Equatable, Hashable, Sendable {
  var id: UUID
  private var storedPath: String
  var path: String {
    get {
      guard !storedPath.isEmpty, let bookmarkData,
        !FileManager.default.fileExists(atPath: storedPath)
      else { return storedPath }
      var stale = false
      return
        (try? URL(
          resolvingBookmarkData: bookmarkData, options: [.withoutUI, .withoutMounting],
          bookmarkDataIsStale: &stale))?.path ?? storedPath
    }
    set {
      storedPath = newValue
      bookmarkData = nil
    }
  }
  var label: String?
  var kind: DockItemKind
  var folderOptions: FolderStackOptions?
  var smartStackSource: SmartStackSource?
  var customIconData: Data?
  var customIconReference: String?
  var bookmarkData: Data?

  /// Source compatibility for code and configs created before typed dock items.
  /// Also written to the config as `appPath` (see `encode(to:)`) so builds that
  /// predate the `path` key can still find the item.
  var appPath: String {
    get { path }
    set { path = newValue }
  }

  /// The legacy separator flag stays encoded so older FreeDock builds can still
  /// recognise separators.
  var isSeparator: Bool {
    kind == .separator
  }

  init(
    id: UUID = UUID(),
    kind: DockItemKind,
    path: String,
    label: String? = nil,
    folderOptions: FolderStackOptions? = nil,
    smartStackSource: SmartStackSource? = nil,
    customIconData: Data? = nil
  ) {
    self.id = id
    self.kind = smartStackSource == nil ? kind : .folder
    self.storedPath =
      kind == .separator || kind == .trash
        || smartStackSource != nil ? "" : path
    self.label = label ?? smartStackSource?.defaultLabel
    self.smartStackSource = smartStackSource
    self.customIconData = customIconData
    customIconReference = nil
    bookmarkData =
      !path.isEmpty && (kind == .document || kind == .folder) && smartStackSource == nil
      ? try? URL(fileURLWithPath: path).bookmarkData(options: [.minimalBookmark]) : nil
    self.folderOptions =
      self.kind == .folder
      ? (folderOptions
        ?? smartStackSource?.defaultOptions
        ?? FolderStackOptions())
      : nil
  }

  /// Legacy initializer retained for application-only call sites.
  init(id: UUID = UUID(), appPath: String, label: String? = nil) {
    self.init(
      id: id,
      kind: .application,
      path: appPath,
      label: label
    )
  }

  static func application(
    at url: URL,
    id: UUID = UUID(),
    label: String? = nil
  ) -> DockItem {
    DockItem(
      id: id,
      kind: .application,
      path: url.standardizedFileURL.path,
      label: label ?? defaultLabel(for: url, kind: .application)
    )
  }

  static func document(
    at url: URL,
    id: UUID = UUID(),
    label: String? = nil
  ) -> DockItem {
    DockItem(
      id: id,
      kind: .document,
      path: url.standardizedFileURL.path,
      label: label ?? defaultLabel(for: url, kind: .document)
    )
  }

  static func folder(
    at url: URL,
    id: UUID = UUID(),
    label: String? = nil,
    options: FolderStackOptions = FolderStackOptions()
  ) -> DockItem {
    DockItem(
      id: id,
      kind: .folder,
      path: url.standardizedFileURL.path,
      label: label ?? defaultLabel(for: url, kind: .folder),
      folderOptions: options
    )
  }

  static func smartStack(
    _ source: SmartStackSource,
    id: UUID = UUID(),
    label: String? = nil,
    options: FolderStackOptions? = nil
  ) -> DockItem {
    DockItem(
      id: id,
      kind: .folder,
      path: "",
      label: label,
      folderOptions: options,
      smartStackSource: source
    )
  }

  static func recentFilesStack(
    id: UUID = UUID(),
    label: String? = nil,
    options: FolderStackOptions? = nil
  ) -> DockItem {
    smartStack(
      .recentFiles,
      id: id,
      label: label,
      options: options
    )
  }

  static func downloadsStack(
    id: UUID = UUID(),
    label: String? = nil,
    options: FolderStackOptions? = nil
  ) -> DockItem {
    smartStack(
      .downloads,
      id: id,
      label: label,
      options: options
    )
  }

  static func separator(id: UUID = UUID()) -> DockItem {
    DockItem(id: id, kind: .separator, path: "")
  }

  static func trash(id: UUID = UUID()) -> DockItem {
    DockItem(id: id, kind: .trash, path: "", label: "Trash")
  }

  /// Classifies a file-system URL for pinning without throwing for stale or invalid drops.
  static func pinnedItem(at url: URL) -> DockItem? {
    guard url.isFileURL else { return nil }

    let standardizedURL = url.standardizedFileURL
    let classificationURL = standardizedURL.resolvingSymlinksInPath()
    var isDirectory: ObjCBool = false
    guard
      FileManager.default.fileExists(
        atPath: classificationURL.path,
        isDirectory: &isDirectory
      )
    else {
      return nil
    }

    let values = try? classificationURL.resourceValues(
      forKeys: [
        .contentTypeKey,
        .isDirectoryKey,
        .isPackageKey,
        .localizedNameKey,
      ]
    )
    let contentType = values?.contentType
    let directory = values?.isDirectory ?? isDirectory.boolValue
    let isApplication =
      directory
      && (DockItemKind.isApplicationBundle(url: standardizedURL, contentType: contentType)
        || DockItemKind.isApplicationBundle(url: classificationURL))

    if isApplication {
      return application(at: standardizedURL)
    }

    let package = values?.isPackage ?? false
    if directory, !package {
      return folder(at: standardizedURL)
    }

    return document(at: standardizedURL)
  }

  func duplicated() -> DockItem {
    var copy = self
    copy.id = UUID()
    return copy
  }

  var fileURL: URL? {
    guard kind != .separator,
      kind != .trash,
      smartStackSource == nil,
      !path.isEmpty
    else {
      return nil
    }
    return URL(fileURLWithPath: path)
  }

  private static func defaultLabel(for url: URL, kind: DockItemKind) -> String {
    let localizedName = (try? url.resourceValues(forKeys: [.localizedNameKey]))?
      .localizedName
    let fallbackName = url.lastPathComponent
    let name =
      localizedName.flatMap { $0.isEmpty ? nil : $0 }
      ?? fallbackName

    return DockItem.displayLabel(label: nil, kind: kind, fileName: name)
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case path
    case appPath
    case label
    case kind
    case folderOptions
    case smartStackSource
    case customIconData
    case customIconReference
    case bookmarkData
    case isSeparator
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // A missing or malformed identifier must not fail the whole config decode.
    id = (try? container.decodeIfPresent(UUID.self, forKey: .id)) ?? UUID()

    let legacySeparator =
      (try? container.decode(Bool.self, forKey: .isSeparator))
      ?? false
    let decodedKind = try? container.decode(DockItemKind.self, forKey: .kind)
    smartStackSource = try? container.decode(
      SmartStackSource.self,
      forKey: .smartStackSource
    )
    kind =
      legacySeparator
      ? .separator
      : (smartStackSource == nil ? (decodedKind ?? .application) : .folder)

    let decodedPath =
      (try? container.decode(String.self, forKey: .path))
      ?? (try? container.decode(String.self, forKey: .appPath))
      ?? ""
    storedPath =
      kind == .separator || kind == .trash || smartStackSource != nil
      ? ""
      : decodedPath
    label =
      (try? container.decode(String.self, forKey: .label))
      ?? smartStackSource?.defaultLabel
    customIconData = try? container.decode(
      Data.self,
      forKey: .customIconData
    )
    customIconReference = try? container.decode(String.self, forKey: .customIconReference)
    bookmarkData = try? container.decode(Data.self, forKey: .bookmarkData)
    if let bookmarkData {
      var stale = false
      if let resolved = try? URL(
        resolvingBookmarkData: bookmarkData, options: [.withoutUI, .withoutMounting],
        bookmarkDataIsStale: &stale)
      {
        if !FileManager.default.fileExists(atPath: storedPath) { storedPath = resolved.path }
        if stale { self.bookmarkData = try? resolved.bookmarkData(options: [.minimalBookmark]) }
      }
    }

    if kind == .folder {
      folderOptions =
        (try? container.decode(FolderStackOptions.self, forKey: .folderOptions))
        ?? smartStackSource?.defaultOptions
        ?? FolderStackOptions()
    } else {
      folderOptions = nil
      smartStackSource = nil
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(path, forKey: .path)
    // Legacy key: a build that predates `path` reads only this one.
    try container.encode(path, forKey: .appPath)
    try container.encodeIfPresent(label, forKey: .label)
    try container.encode(kind, forKey: .kind)
    try container.encodeIfPresent(folderOptions, forKey: .folderOptions)
    try container.encodeIfPresent(
      smartStackSource,
      forKey: .smartStackSource
    )
    try container.encodeIfPresent(customIconData, forKey: .customIconData)
    if customIconData == nil {
      try container.encodeIfPresent(customIconReference, forKey: .customIconReference)
    }
    try container.encodeIfPresent(bookmarkData, forKey: .bookmarkData)
    try container.encode(isSeparator, forKey: .isSeparator)
  }
}

extension DockItem {
  /// The fields that determine a rendered presentation. Item identity is
  /// deliberately excluded: two items that render identically should share a
  /// cached presentation even if one was re-created.
  struct RenderKey: Hashable, Sendable {
    let kind: DockItemKind
    let path: String
    let label: String?
    let folderOptions: FolderStackOptions?
    let smartStackSource: SmartStackSource?
    let customIconData: Data?

    init(_ item: DockItem) {
      kind = item.kind
      path = item.path
      label = item.label
      folderOptions = item.folderOptions
      smartStackSource = item.smartStackSource
      customIconData = item.customIconData
    }
  }

  var renderKey: RenderKey {
    RenderKey(self)
  }

  /// The display-label rule shared by item creation, presentation and Quick
  /// Launch: a non-empty user label wins; otherwise the supplied file-system
  /// name, with the `.app` extension removed for applications.
  static func displayLabel(label: String?, kind: DockItemKind, fileName: String) -> String {
    let base = label?.trimmedNonEmpty ?? fileName
    return kind == .application ? (base as NSString).deletingPathExtension : base
  }

  /// Applies the same rule to a caller-supplied file name (for example the
  /// localized display name a presentation resolves).
  func displayLabel(fileName: String) -> String {
    Self.displayLabel(label: label, kind: kind, fileName: fileName)
  }

  /// The display label derived from this item's stored values, without touching
  /// the filesystem.
  var displayLabel: String {
    if let label = label?.trimmedNonEmpty {
      return label
    }
    if kind == .trash {
      return "Trash"
    }
    if let smartStackSource {
      return smartStackSource.defaultLabel
    }
    let component = URL(fileURLWithPath: path).lastPathComponent
    guard !component.isEmpty else {
      return ""
    }
    return displayLabel(fileName: component)
  }
}

extension DockItemKind {
  /// Whether a file-system URL looks like an application bundle: an `.app`
  /// package or an application content type. Callers that also need the URL to
  /// be a directory check that themselves.
  static func isApplicationBundle(url: URL, contentType: UTType? = nil) -> Bool {
    url.pathExtension.caseInsensitiveCompare("app") == .orderedSame
      || contentType?.conforms(to: .application) == true
  }
}
