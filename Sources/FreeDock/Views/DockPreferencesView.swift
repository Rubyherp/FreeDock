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

  @State var page: PreferencesPage = .dock
  @State var dockTab: DockSettingsTab = .appearance
  @State var appTab: AppSettingsTab = .general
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

      Divider()

      HStack {
        Text("DOCKS").font(.system(size: 10, weight: .semibold)).tracking(0.8)
        Spacer()
        Text("\(store.docks.count)").font(.caption.monospacedDigit())
      }
      .foregroundStyle(.tertiary)
      .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 6)

      dockBrowser

      Divider()

      sidebarToolbar

      Divider().padding(.horizontal, 16)
      Button {
        page = .application
        store.settingsSearchText = ""
      } label: {
        HStack(spacing: 10) {
          Image(systemName: "gearshape").frame(width: 20)
          Text("App Settings")
          Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(
          page == .application ? Color.primary.opacity(0.07) : .clear,
          in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .padding(10)
      .accessibilityAddTraits(page == .application ? .isSelected : [])
    }
  }

  @ViewBuilder
  var dockBrowser: some View {
    if store.docks.isEmpty {
      VStack(spacing: 8) {
        Image(systemName: "dock.rectangle").font(.system(size: 24, weight: .light))
        Text("No docks yet").font(.callout.weight(.medium))
        Text("Use + below to create one.").font(.caption).foregroundStyle(.secondary)
      }
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .padding()
    } else {
      ScrollView {
        LazyVStack(spacing: 4) {
          ForEach(store.docks) { dock in
            let selected = page == .dock && store.selectedDockID == dock.id
            Button {
              store.selectedDockID = dock.id
              page = .dock
              store.settingsSearchText = ""
            } label: {
              HStack(spacing: 10) {
                Image(
                  systemName: dock.orientation == .horizontal
                    ? "rectangle.bottomthird.inset.filled" : "rectangle.leadingthird.inset.filled"
                )
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(selected ? Color.accentColor : .secondary)
                .frame(width: 28, height: 32)
                VStack(alignment: .leading, spacing: 3) {
                  Text(dock.name)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                  Text(dockSubtitle(for: dock))
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
              }
              .padding(.horizontal, 10).padding(.vertical, 8)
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
              page = .dock
            }
          }
        }.padding(.horizontal, 10).padding(.top, 4)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  var sidebarToolbar: some View {
    HStack(spacing: 4) {
      Menu {
        Button {
          store.perform(.createDock(.horizontal))
          page = .dock
        } label: {
          Label("Horizontal Dock", systemImage: "rectangle.split.3x1")
        }

        Button {
          store.perform(.createDock(.vertical))
          page = .dock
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
    } else if page == .application {
      applicationDetail
    } else if let dock = store.selectedDock {
      VStack(alignment: .leading, spacing: 0) {
        dockHeader(dock)
        DockPreferencesPreview(dock: dock)
          .padding(.horizontal, 28).padding(.bottom, 22)
        Picker("Dock settings", selection: $dockTab) {
          ForEach(DockSettingsTab.allCases) { tab in
            Text(tab.rawValue).tag(tab)
          }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 28).padding(.bottom, 20)
        ScrollView {
          VStack(alignment: .leading, spacing: 22) {
            switch dockTab {
            case .appearance: appearanceSection(for: dock)
            case .layout:
              iconsLayoutSection(for: dock)
              placementSection(for: dock)
            case .content: contentSection(for: dock)
            case .behavior:
              behaviorSection(for: dock)
              reuseSection(for: dock)
            }
          }
          .padding(.horizontal, 28).padding(.bottom, 28)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(dockTab)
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

  func dockHeader(_ dock: DockConfig) -> some View {
    HStack(alignment: .center) {
      VStack(alignment: .leading, spacing: 5) {
        Text(dock.name).font(.system(size: 24, weight: .semibold))
        Text(
          "\(dock.items.filter { !$0.isSeparator }.count) items · \(store.displayLabel(for: dock))"
        )
        .font(.callout).foregroundStyle(.secondary)
      }
      Spacer()
      Menu {
        dockActions(for: dock.id)
      } label: {
        Image(systemName: "ellipsis.circle").font(.system(size: 19, weight: .light))
      }
      .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
      .help("Manage \(dock.name)")
      .accessibilityLabel("Manage \(dock.name)")
    }
    .padding(28)
  }

  var applicationDetail: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 5) {
        Text("App Settings").font(.system(size: 24, weight: .semibold))
        Text("Shortcuts, privacy, and your profiles.")
          .font(.callout).foregroundStyle(.secondary)
      }.padding(28)
      Picker("App settings", selection: $appTab) {
        ForEach(AppSettingsTab.allCases) { tab in Text(tab.rawValue).tag(tab) }
      }
      .pickerStyle(.segmented)
      .labelsHidden().padding(.horizontal, 28).padding(.bottom, 22)
      ScrollView {
        VStack(alignment: .leading, spacing: 22) {
          switch appTab {
          case .general: generalSection
          case .profiles: profileAutomationSection
          case .privacy: permissionsSection
          case .backups: configurationSection
          }
        }
        .padding(.horizontal, 28).padding(.bottom, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
      }.id(appTab)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  var searchResults: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        VStack(alignment: .leading, spacing: 5) {
          Text("Search Settings").font(.system(size: 24, weight: .semibold))
          Text("Results for “\(store.settingsSearchText)”").foregroundStyle(.secondary)
        }.padding(.bottom, 4)
        if let dock = store.selectedDock {
          appearanceSection(for: dock)
          iconsLayoutSection(for: dock)
          placementSection(for: dock)
          behaviorSection(for: dock)
          contentSection(for: dock)
          reuseSection(for: dock)
        }
        generalSection
        profileAutomationSection
        permissionsSection
        configurationSection
      }
      .padding(28).frame(maxWidth: .infinity, alignment: .leading)
    }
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
      if PreferencesSearchMatcher.matches(
        query: store.settingsSearchText,
        text: title + " " + searchKeywords(for: title)
      ) {
        VStack(alignment: .leading, spacing: 10) {
          Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary)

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
  }

  func searchKeywords(for sectionTitle: String) -> String {
    switch sectionTitle {
    case "General":
      return "launch login shortcut keyboard quick launch show hide switch profiles"
    case "Profile Automation":
      return "workflow rules application app frontmost display monitor connect"
    case "Permissions":
      return "privacy accessibility screen recording thumbnails windows"
    case "Backup & Restore":
      return "configuration import export json backup restore"
    case "Appearance":
      return "theme style glass solid opacity blur corner radius shadow"
    case "Fine-tuning":
      return "appearance theme style glass solid opacity blur corner radius shadow saved details"
    case "Icons & Layout":
      return "icon size magnification zoom spacing running indicators"
    case "Placement":
      return "display monitor orientation horizontal vertical position"
    case "Behavior":
      return "auto hide delay edge reveal fullscreen quick launch search all docks profile"
    case "Content":
      return
        "recent running apps trash files folders downloads stack import dock history pinned items reorder labels rename remove"
    case "Reuse & Reset":
      return "defaults copy other docks reset"
    default:
      return ""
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
    action: @escaping () -> Void
  ) -> some View {
    HStack(spacing: 18) {
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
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

  var orientationBinding: Binding<Orientation> {
    Binding(
      get: { store.selectedDock?.orientation ?? .horizontal },
      set: { store.updateSelected(.orientation($0)) }
    )
  }

  var launchAtLoginBinding: Binding<Bool> {
    Binding(
      get: { store.launchAtLoginState.isEnabled },
      set: { store.setLaunchAtLoginEnabled($0) }
    )
  }

  var dynamicApplicationsBinding: Binding<Bool> {
    Binding(
      get: { store.selectedDock?.showDynamicApplications ?? false },
      set: { store.updateSelected(.showDynamicApplications($0)) }
    )
  }

  var dynamicApplicationLimitBinding: Binding<Int> {
    Binding(
      get: { store.selectedDock?.dynamicApplicationLimit ?? 5 },
      set: { store.updateSelected(.dynamicApplicationLimit($0)) }
    )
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
    Binding(
      get: { store.selectedDock?.iconSize ?? 48 },
      set: { store.updateSelected(.iconSize($0)) }
    )
  }

  var magnificationBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.magnification ?? 1.30 },
      set: { store.updateSelected(.magnification($0)) }
    )
  }

  var magnificationEnabledBinding: Binding<Bool> {
    Binding(
      get: { store.selectedDock?.magnificationEnabled ?? true },
      set: { store.updateSelected(.magnificationEnabled($0)) }
    )
  }

  var itemSpacingBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.itemSpacing ?? 3 },
      set: { store.updateSelected(.itemSpacing($0)) }
    )
  }

  var appearanceBinding: Binding<DockAppearance> {
    Binding(
      get: { store.selectedDock?.appearance ?? .glass },
      set: { store.updateSelected(.appearance($0)) }
    )
  }

  var surfaceOpacityBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.surfaceOpacity ?? 1 },
      set: { store.updateSelected(.surfaceOpacity($0)) }
    )
  }

  var blurStyleBinding: Binding<DockBlurStyle> {
    Binding(
      get: { store.selectedDock?.blurStyle ?? .regular },
      set: { store.updateSelected(.blurStyle($0)) }
    )
  }

  var cornerRadiusBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.cornerRadius ?? 18 },
      set: { store.updateSelected(.cornerRadius($0)) }
    )
  }

  var shadowStrengthBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.shadowStrength ?? 1 },
      set: { store.updateSelected(.shadowStrength($0)) }
    )
  }

  var runningIndicatorsBinding: Binding<Bool> {
    Binding(
      get: { store.selectedDock?.showRunningIndicators ?? true },
      set: { store.updateSelected(.showRunningIndicators($0)) }
    )
  }

  var autoHideBinding: Binding<Bool> {
    Binding(
      get: { store.selectedDock?.autoHideWhenDocked ?? true },
      set: { store.updateSelected(.autoHideWhenDocked($0)) }
    )
  }

  var autoHideDelayBinding: Binding<Double> {
    Binding(
      get: { store.selectedDock?.autoHideDelay ?? 1 },
      set: { store.updateSelected(.autoHideDelay($0)) }
    )
  }
}
