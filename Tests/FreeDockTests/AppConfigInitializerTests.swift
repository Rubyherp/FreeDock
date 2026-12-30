import Foundation
import Testing

@testable import FreeDock

@Suite("App configuration initialisers")
struct AppConfigInitializerTests {
  @Test("Docks initialiser matches the profiles initialiser with the same profile")
  func docksInitialiserDelegatesToProfiles() throws {
    let now = Date(timeIntervalSince1970: 1_000)
    let docks = [DockConfig(name: "Main"), DockConfig(name: "Secondary")]
    let recentFiles = [
      RecentFileRecord(path: "/Users/example/older.txt", lastOpenedAt: now.addingTimeInterval(-60)),
      RecentFileRecord(path: "/Users/example/newer.txt", lastOpenedAt: now),
      RecentFileRecord(
        path: "/Users/example/newer.txt",
        lastOpenedAt: now.addingTimeInterval(-120)
      ),
      RecentFileRecord(path: "relative/not-a-file.txt", lastOpenedAt: now),
    ]
    let recentApplications = [
      RecentApplicationRecord(
        bundleIdentifier: "com.example.Old",
        path: "/Applications/Old.app",
        displayName: "Old",
        lastUsedAt: now.addingTimeInterval(-60)
      ),
      RecentApplicationRecord(
        bundleIdentifier: "com.example.New",
        path: "/Applications/New.app",
        displayName: "New",
        lastUsedAt: now
      ),
      RecentApplicationRecord(
        bundleIdentifier: "com.example.New",
        path: "/Applications/New.app",
        displayName: "Duplicate",
        lastUsedAt: now.addingTimeInterval(-30)
      ),
    ]
    let themes = [DockTheme(name: "Graphite", dock: docks[0])]
    let shortcuts = GlobalShortcutSettings(
      profileShortcuts: [
        ProfileShortcutAssignment(profileID: UUID(), shortcut: nil)
      ]
    )

    let fromDocks = AppConfig(
      docks: docks,
      recentFiles: recentFiles,
      globalShortcuts: shortcuts,
      recentApplications: recentApplications,
      themes: themes,
      lockPositions: true
    )
    let profile = try #require(fromDocks.profiles.first)
    #expect(fromDocks.profiles.count == 1)
    #expect(profile.name == "Default")
    #expect(profile.docks.map(\.id) == docks.map(\.id))
    #expect(fromDocks.activeProfileID == profile.id)

    let fromProfiles = AppConfig(
      profiles: [DockProfile(id: profile.id, name: "Default", docks: docks)],
      activeProfileID: profile.id,
      recentFiles: recentFiles,
      globalShortcuts: shortcuts,
      recentApplications: recentApplications,
      themes: themes,
      lockPositions: true
    )

    #expect(fromDocks.profiles == fromProfiles.profiles)
    #expect(fromDocks.activeProfileID == fromProfiles.activeProfileID)
    #expect(fromDocks.recentFiles == fromProfiles.recentFiles)
    #expect(
      fromDocks.recentFiles.map(\.path)
        == ["/Users/example/newer.txt", "/Users/example/older.txt"]
    )
    #expect(fromDocks.globalShortcuts == fromProfiles.globalShortcuts)
    #expect(fromDocks.recentApplications == fromProfiles.recentApplications)
    #expect(
      fromDocks.recentApplications.map(\.bundleIdentifier)
        == ["com.example.New", "com.example.Old"]
    )
    #expect(fromDocks.themes == fromProfiles.themes)
    #expect(fromDocks.lockPositions == fromProfiles.lockPositions)
  }

  @Test("Docks initialiser defaults match the profiles initialiser defaults")
  func docksInitialiserDefaults() throws {
    let fromDocks = AppConfig()
    let profile = try #require(fromDocks.profiles.first)
    let fromProfiles = AppConfig(
      profiles: [DockProfile(id: profile.id, name: "Default")],
      activeProfileID: profile.id
    )

    #expect(fromDocks.profiles == fromProfiles.profiles)
    #expect(fromDocks.activeProfileID == fromProfiles.activeProfileID)
    #expect(fromDocks.recentFiles.isEmpty)
    #expect(fromDocks.recentApplications.isEmpty)
    #expect(fromDocks.themes.isEmpty)
    #expect(!fromDocks.lockPositions)
    #expect(fromDocks.globalShortcuts == fromProfiles.globalShortcuts)
  }
}
