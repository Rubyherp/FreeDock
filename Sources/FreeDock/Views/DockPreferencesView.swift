import AppKit
import SwiftUI

extension Notification.Name {
  static let freeDockFocusSettingsSearch = Notification.Name(
    "FreeDockFocusSettingsSearch"
  )
}

struct DockPreferencesView: View {
  @ObservedObject var store: DockPreferencesStore
  @Environment(\.colorSchemeContrast) var colorSchemeContrast
  @FocusState private var isSettingsSearchFocused: Bool

  @State var pane: PreferencesPane = .appearance
  @State var expandedAppearanceDetails = false

  var isSearching: Bool {
    !store.settingsSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var body: some View {
    HSplitView {
      sidebar
        .frame(minWidth: 215, idealWidth: 225, maxWidth: 250)
        .background(.regularMaterial)

      detail
        .frame(minWidth: 580, maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(minWidth: 820, minHeight: 640)
    .background(Color(nsColor: .windowBackgroundColor))
    .onAppear {
      store.refreshPermissions()
      store.refreshLaunchAtLogin()
    }
    .onReceive(
      NotificationCenter.default.publisher(
        for: NSApplication.didBecomeActiveNotification
      )
    ) { _ in
      store.refreshPermissions()
      store.refreshLaunchAtLogin()
    }
    .onReceive(
      NotificationCenter.default.publisher(
        for: .freeDockFocusSettingsSearch
      )
    ) { _ in
      isSettingsSearchFocused = true
    }
  }

  var sidebar: some View {
    VStack(alignment: .leading, spacing: 0) {
      profileHeader
      searchField
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          sidebarHeader("DOCKS", detail: store.docks.isEmpty ? nil : "\(store.docks.count)")
          dockBrowserRows
          sidebarToolbar
          if let dock = store.selectedDock {
            sidebarHeader(dock.name.uppercased(), detail: nil)
            ForEach(PreferencesPane.allCases.filter { $0.group == .dock }) { rowPane in
              paneRow(rowPane)
            }
          }
          sidebarHeader("APP", detail: nil)
          ForEach(PreferencesPane.allCases.filter { $0.group == .application }) { rowPane in
            paneRow(rowPane)
          }
        }
        .padding(.vertical, 8)
      }
    }
  }

  var searchField: some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass")
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
      TextField(
        "Search Settings",
        text: $store.settingsSearchText
      )
      .textFieldStyle(.plain)
      .focused($isSettingsSearchFocused)
      .accessibilityLabel("Search FreeDock settings")

      if !store.settingsSearchText.isEmpty {
        Button {
          store.settingsSearchText = ""
          isSettingsSearchFocused = true
        } label: {
          Image(systemName: "xmark.circle.fill")
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear settings search")
      }
    }
    .padding(.horizontal, 9)
    .frame(height: 28)
    .background(
      RoundedRectangle(cornerRadius: 7, style: .continuous)
        .fill(Color(nsColor: .controlBackgroundColor))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 7, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
    )
    .padding(.horizontal, 12)
    .padding(.bottom, 10)
  }

  func sidebarHeader(_ title: String, detail: String?) -> some View {
    HStack {
      Text(title).font(.system(size: 10, weight: .semibold)).tracking(0.8)
      Spacer()
      if let detail {
        Text(detail).font(.caption.monospacedDigit())
      }
    }
    .foregroundStyle(.tertiary)
    .padding(.horizontal, 18)
    .padding(.top, 12)
    .padding(.bottom, 4)
  }

  /// Sidebar row for one pane. Panes are peers, so this list carries the whole
  /// hierarchy: there is no second tab bar between the sidebar and the controls.
  func paneRow(_ rowPane: PreferencesPane) -> some View {
    let selected = pane == rowPane && !isSearching
    return Button {
      pane = rowPane
    } label: {
      HStack(spacing: 9) {
        Image(systemName: rowPane.symbol)
          .font(.system(size: 12))
          .foregroundStyle(selected ? Color.accentColor : .secondary)
          .frame(width: 18)
        Text(rowPane.title)
          .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
          .foregroundStyle(.primary)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(
        selected ? Color.accentColor.opacity(0.10) : .clear,
        in: RoundedRectangle(cornerRadius: 7)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .padding(.horizontal, 8)
  }

  @ViewBuilder
  var dockBrowserRows: some View {
    if store.docks.isEmpty {
      VStack(spacing: 6) {
        Image(systemName: "dock.rectangle").font(.system(size: 20, weight: .light))
        Text("No docks yet").font(.callout.weight(.medium))
        Text("Use + to create one.").font(.caption).foregroundStyle(.secondary)
      }
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 14)
    } else {
      ForEach(store.docks) { dock in
        let selected = store.selectedDockID == dock.id && !isSearching
        Button {
          store.selectedDockID = dock.id
          store.settingsSearchText = ""
        } label: {
          HStack(spacing: 10) {
            Image(
              systemName: dock.orientation == .horizontal
                ? "rectangle.bottomthird.inset.filled" : "rectangle.leadingthird.inset.filled"
            )
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(selected ? Color.accentColor : .secondary)
            .frame(width: 28, height: 30)
            VStack(alignment: .leading, spacing: 2) {
              Text(dock.name)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(.primary)
              Text(dockSubtitle(for: dock))
                .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 0)
          }
          .padding(.horizontal, 10).padding(.vertical, 7)
          .background(
            selected ? Color.accentColor.opacity(0.10) : .clear,
            in: RoundedRectangle(cornerRadius: 8)
          )
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { dockActions(for: dock.id) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(dock.name)
        .accessibilityValue(dockSubtitle(for: dock))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onMoveCommand { direction in
          guard let index = store.docks.firstIndex(where: { $0.id == store.selectedDockID })
          else { return }
          let offset = direction == .up ? -1 : direction == .down ? 1 : 0
          let destination = (index + offset).clamped(to: 0...(store.docks.count - 1))
          store.selectedDockID = store.docks[destination].id
        }
        .padding(.horizontal, 8)
      }
    }
  }

  var sidebarToolbar: some View {
    HStack(spacing: 4) {
      Menu {
        Button {
          store.perform(.createDock(.horizontal))
          pane = .appearance
        } label: {
          Label("Horizontal Dock", systemImage: "rectangle.split.3x1")
        }

        Button {
          store.perform(.createDock(.vertical))
          pane = .appearance
        } label: {
          Label("Vertical Dock", systemImage: "rectangle.split.1x2")
        }
      } label: {
        Image(systemName: "plus")
          .font(.system(size: 13, weight: .semibold))
          .frame(width: 24, height: 22)
          .contentShape(Rectangle())
      }
      .menuStyle(.borderlessButton).menuIndicator(.hidden)
      .fixedSize()
      .help("New Dock")
      .accessibilityLabel("New Dock")

      Spacer()

      if let dockID = store.selectedDockID {
        Menu {
          dockActions(for: dockID)
        } label: {
          Image(systemName: "ellipsis")
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 24, height: 22)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize()
        .help("Manage Selected Dock")
        .accessibilityLabel("Manage Selected Dock")
      }
    }
    .padding(.horizontal, 9)
    .padding(.vertical, 6)
  }

  @ViewBuilder
  func dockActions(for dockID: UUID) -> some View {
    Button {
      store.perform(.renameDock(dockID))
    } label: {
      Label("Rename Dock…", systemImage: "pencil")
    }

    Button {
      store.perform(.duplicateDock(dockID))
    } label: {
      Label("Duplicate Dock", systemImage: "plus.square.on.square")
    }

    Divider()

    Button(role: .destructive) {
      store.perform(.deleteDock(dockID))
    } label: {
      Label("Delete Dock…", systemImage: "trash")
    }
  }

  @ViewBuilder
  var detail: some View {
    if isSearching {
      searchResults
    } else if pane.group == .dock, let dock = store.selectedDock {
      VStack(alignment: .leading, spacing: 0) {
        paneHeader(title: dock.name, subtitle: pane.subtitle, dock: dock)
        if showsPreview {
          DockPreferencesPreview(dock: dock)
            .padding(.horizontal, 28).padding(.bottom, 18)
        }
        ScrollView {
          VStack(alignment: .leading, spacing: 22) {
            dockPaneContent(for: dock)
          }
          .padding(.horizontal, 28).padding(.bottom, 28)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(pane)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    } else if pane.group == .application {
      VStack(alignment: .leading, spacing: 0) {
        paneHeader(title: pane.title, subtitle: pane.subtitle, dock: nil)
        ScrollView {
          VStack(alignment: .leading, spacing: 22) {
            switch pane {
            case .general: generalSection
            case .profiles: profileAutomationSection
            case .privacy: permissionsSection
            case .backups: configurationSection
            // Dock panes are rendered by the branch above.
            case .appearance, .layout, .content, .behavior: EmptyView()
            }
          }
          .padding(.horizontal, 28).padding(.bottom, 28)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(pane)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    } else {
      VStack(spacing: 14) {
        Image(systemName: "dock.rectangle").font(.system(size: 40, weight: .ultraLight))
        Text("A little space for your favorites").font(.title3.weight(.medium))
        Text("Create a dock, then make it feel at home.").foregroundStyle(.secondary)
        Button("Create a Dock") { store.perform(.createDock(.horizontal)) }
          .buttonStyle(.borderedProminent).padding(.top, 4)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  /// The preview shows what the two panes that change the dock's shape do; on
  /// Content and Behavior it was pinned to 154 pt of the viewport for nothing.
  var showsPreview: Bool {
    pane == .appearance || pane == .layout
  }

  @ViewBuilder
  func dockPaneContent(for dock: DockConfig) -> some View {
    switch pane {
    case .appearance: appearanceSection(for: dock)
    case .layout:
      iconsLayoutSection(for: dock)
      placementSection(for: dock)
    case .content: contentSection(for: dock)
    case .behavior:
      behaviorSection(for: dock)
      reuseSection(for: dock)
    // App panes do not depend on the selected dock; `detail` renders them.
    case .general, .profiles, .privacy, .backups: EmptyView()
    }
  }

  /// Pane title plus the scope it edits, so "Saved themes" inside Appearance no
  /// longer reads as a per-dock setting.
  func paneHeader(title: String, subtitle: String, dock: DockConfig?) -> some View {
    HStack(alignment: .center) {
      VStack(alignment: .leading, spacing: 5) {
        Text(title).font(.system(size: 24, weight: .semibold))
        Text(subtitle).font(.callout).foregroundStyle(.secondary)
        if let dock {
          Text(
            "\(dock.items.filter { !$0.isSeparator }.count) items · \(store.displayLabel(for: dock))"
          )
          .font(.caption).foregroundStyle(.tertiary)
        }
      }
      Spacer()
      if let dock {
        Menu {
          dockActions(for: dock.id)
        } label: {
          Image(systemName: "ellipsis.circle").font(.system(size: 19, weight: .light))
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("Manage \(dock.name)")
        .accessibilityLabel("Manage \(dock.name)")
      }
    }
    .padding(28)
  }

  /// Results are rows, not whole sections: the old search matched section titles
  /// and a hardcoded keyword string, so "Add" or "Delete" matched nothing and a
  /// hit landed you on a card with no idea which control it meant.
  var searchResults: some View {
    let hits = PreferencesCatalog.search(store.settingsSearchText)
    let query = store.settingsSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
    return ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        VStack(alignment: .leading, spacing: 5) {
          Text("Search").font(.system(size: 24, weight: .semibold))
          Text(
            hits.isEmpty
              ? "No settings match \u{201C}\(query)\u{201D}."
              : "\(hits.count) \(hits.count == 1 ? "setting" : "settings") for \u{201C}\(query)\u{201D}"
          )
          .font(.callout).foregroundStyle(.secondary)
        }

        if hits.isEmpty {
          Text(
            "Try \u{201C}size\u{201D}, \u{201C}hide\u{201D}, \u{201C}display\u{201D}, or \u{201C}shortcut\u{201D}."
          )
          .font(.caption).foregroundStyle(.tertiary)
        } else {
          VStack(spacing: 0) {
            ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
              searchResultRow(hit)
              if index != hits.count - 1 {
                Divider().padding(.leading, 14)
              }
            }
          }
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(Color(nsColor: .controlBackgroundColor))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .strokeBorder(Color.primary.opacity(colorSchemeContrast == .increased ? 0.28 : 0.10))
          )
        }
      }
      .padding(28)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  func searchResultRow(_ hit: PreferencesSearchHit) -> some View {
    Button {
      // "Glass blur", "Corner radius", "Shadow" and "Saved themes" live inside
      // the collapsed "Details & saved themes" disclosure; a hit that leaves it
      // closed lands on a pane with the named control hidden.
      if hit.row.pane == .appearance { expandedAppearanceDetails = true }
      pane = hit.row.pane
      store.settingsSearchText = ""
    } label: {
      HStack(spacing: 8) {
        Text(hit.row.title).font(.system(size: 12.5))
        if hit.row.scope.needsChip(in: hit.row.pane) {
          PreferencesScopeChip(scope: hit.row.scope)
        }
        Spacer(minLength: 12)
        Text(hit.row.pane.title)
          .font(.system(size: 11)).foregroundStyle(.secondary)
        Image(systemName: "chevron.right")
          .font(.system(size: 9, weight: .semibold))
          .foregroundStyle(.tertiary)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 9)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(hit.row.title), \(hit.row.pane.title)")
  }

  var permissionsSection: some View {
    settingsSection(
      title: "Permissions",
      symbol: "lock.shield.fill"
    ) {
      Text(
        "Window discovery and thumbnails stay on this Mac. FreeDock never uploads window titles or images, and thumbnail images are cleared from memory when the preview closes."
      )
      .font(.caption)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)

      Divider()

      let presentations =
        store.permissionState.presentations
      ForEach(presentations) { presentation in
        permissionRow(presentation)

        if presentation.id != presentations.last?.id {
          Divider()
        }
      }
    }
  }

  func settingsSection<Content: View>(
    title: String,
    symbol: String,
    @ViewBuilder content: () -> Content
  ) -> some View {
    Group {
      VStack(alignment: .leading, spacing: 10) {
        Label {
          Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary)
        } icon: {
          Image(systemName: symbol)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .labelStyle(.titleAndIcon)

        VStack(spacing: 13) {
          content()
        }
        .padding(18)
        .background(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(
              Color.primary.opacity(
                colorSchemeContrast == .increased
                  ? 0.32
                  : 0.045
              ),
              lineWidth: colorSchemeContrast == .increased
                ? 1.5
                : 1
            )
        )
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel("\(title) settings")
    }
  }

  func settingRow<Content: View>(
    _ title: String,
    @ViewBuilder control: () -> Content
  ) -> some View {
    HStack(spacing: 20) {
      Text(title)
        .frame(maxWidth: .infinity, alignment: .leading)
      control()
    }
  }

  func sliderRow(
    title: String,
    value: Binding<Double>,
    range: ClosedRange<Double>,
    step: Double,
    valueText: String
  ) -> some View {
    HStack(spacing: 14) {
      Text(title)
        .frame(width: 140, alignment: .leading)
      Slider(
        value: Binding(
          get: { value.wrappedValue },
          set: { value.wrappedValue = (($0 / step).rounded() * step).clamped(to: range) }
        ), in: range
      )
      .accessibilityLabel(title)
      .accessibilityValue(valueText)
      Text(valueText)
        .font(.system(.body, design: .monospaced))
        .foregroundStyle(.secondary)
        .frame(width: 58, alignment: .trailing)
    }
  }

  func actionRow(
    title: String,
    description: String,
    buttonTitle: String,
    isDisabled: Bool = false,
    scope: PreferencesScope? = nil,
    pane: PreferencesPane? = nil,
    action: @escaping () -> Void
  ) -> some View {
    HStack(spacing: 18) {
      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 6) {
          Text(title)
          if let scope, let pane, scope.needsChip(in: pane) {
            PreferencesScopeChip(scope: scope)
          }
        }
        Text(description)
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Button(buttonTitle, action: action)
        .frame(width: 76)
        .disabled(isDisabled)
    }
  }

  /// A binding onto one field of the selected dock. Reads fall back to
  /// `fallback` while no dock is selected; writes go through `updateSelected`
  /// so clamping and persistence stay in one place.
  func dockBinding<Value>(
    _ keyPath: KeyPath<DockConfig, Value>,
    default fallback: Value,
    change: @escaping (Value) -> DockPreferenceChange
  ) -> Binding<Value> {
    Binding(
      get: { store.selectedDock?[keyPath: keyPath] ?? fallback },
      set: { store.updateSelected(change($0)) }
    )
  }

  var orientationBinding: Binding<Orientation> {
    dockBinding(\.orientation, default: .horizontal, change: DockPreferenceChange.orientation)
  }

  var launchAtLoginBinding: Binding<Bool> {
    Binding(
      get: { store.launchAtLoginState.isEnabled },
      set: { store.setLaunchAtLoginEnabled($0) }
    )
  }

  var dynamicApplicationsBinding: Binding<Bool> {
    dockBinding(
      \.showDynamicApplications, default: false,
      change: DockPreferenceChange.showDynamicApplications)
  }

  var dynamicApplicationLimitBinding: Binding<Int> {
    dockBinding(
      \.dynamicApplicationLimit, default: 5, change: DockPreferenceChange.dynamicApplicationLimit)
  }

  func displaySelectionBinding(for dock: DockConfig) -> Binding<UUID?> {
    Binding(
      get: { store.selectedDock?.displayPlacement?.displayID },
      set: { store.perform(.setDockDisplay(dock.id, $0)) }
    )
  }

  func isPreferredDisplayUnavailable(for dock: DockConfig) -> Bool {
    guard let displayID = dock.displayPlacement?.displayID else { return false }
    return !store.isDisplayConnected(displayID)
  }

  func dockSubtitle(for dock: DockConfig) -> String {
    let orientation =
      dock.orientation == .horizontal
      ? "Horizontal"
      : "Vertical"
    return "\(orientation) · \(store.displayLabel(for: dock))"
  }

  func displayHelpText(for dock: DockConfig) -> String {
    if isPreferredDisplayUnavailable(for: dock) {
      return "Temporarily shown on the main display. It will return when this display reconnects."
    }
    if dock.displayPlacement == nil {
      return "Uses the display where this dock is currently positioned."
    }
    return "Keeps this dock on the selected display."
  }

  var iconSizeBinding: Binding<Double> {
    dockBinding(\.iconSize, default: 48, change: DockPreferenceChange.iconSize)
  }

  var magnificationBinding: Binding<Double> {
    dockBinding(\.magnification, default: 1.30, change: DockPreferenceChange.magnification)
  }

  var magnificationEnabledBinding: Binding<Bool> {
    dockBinding(
      \.magnificationEnabled, default: true, change: DockPreferenceChange.magnificationEnabled)
  }

  var itemSpacingBinding: Binding<Double> {
    dockBinding(\.itemSpacing, default: 3, change: DockPreferenceChange.itemSpacing)
  }

  var appearanceBinding: Binding<DockAppearance> {
    dockBinding(\.appearance, default: .glass, change: DockPreferenceChange.appearance)
  }

  var surfaceOpacityBinding: Binding<Double> {
    dockBinding(\.surfaceOpacity, default: 1, change: DockPreferenceChange.surfaceOpacity)
  }

  var blurStyleBinding: Binding<DockBlurStyle> {
    dockBinding(\.blurStyle, default: .regular, change: DockPreferenceChange.blurStyle)
  }

  var cornerRadiusBinding: Binding<Double> {
    dockBinding(\.cornerRadius, default: 18, change: DockPreferenceChange.cornerRadius)
  }

  var shadowStrengthBinding: Binding<Double> {
    dockBinding(\.shadowStrength, default: 1, change: DockPreferenceChange.shadowStrength)
  }

  var runningIndicatorsBinding: Binding<Bool> {
    dockBinding(
      \.showRunningIndicators, default: true, change: DockPreferenceChange.showRunningIndicators)
  }

  var autoHideBinding: Binding<Bool> {
    dockBinding(
      \.autoHideWhenDocked, default: true, change: DockPreferenceChange.autoHideWhenDocked)
  }

  var autoHideDelayBinding: Binding<Double> {
    dockBinding(\.autoHideDelay, default: 1, change: DockPreferenceChange.autoHideDelay)
  }
}
