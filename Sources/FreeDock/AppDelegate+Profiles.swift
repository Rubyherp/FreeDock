import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  @objc func switchProfile(_ sender: NSMenuItem) {
    guard let profileID = sender.representedObject as? UUID else { return }
    activateProfile(profileID)
  }

  func activateProfile(_ profileID: UUID) {
    guard profileID != configManager.config.activeProfileID,
      configManager.config.profiles.contains(where: { $0.id == profileID })
    else { return }

    saveAllPositions()
    if !isActivatingDisplayAutomation { displayAutomationFallback = nil }
    closeAllDockPanels()
    configManager.config.activeProfileID = profileID
    restoreDocks()
    configManager.save()
    rebuildMenu()
  }

  func configureProfileAutomation() {
    guard !observesProfileAutomation else { return }
    observesProfileAutomation = true
    NSWorkspace.shared.notificationCenter.addObserver(
      self,
      selector: #selector(applicationDidActivateForProfileAutomation(_:)),
      name: NSWorkspace.didActivateApplicationNotification,
      object: nil
    )
  }

  @objc func applicationDidActivateForProfileAutomation(
    _ notification: Notification
  ) {
    guard
      let application = notification.userInfo?[
        NSWorkspace.applicationUserInfoKey
      ] as? NSRunningApplication,
      application.processIdentifier
        != ProcessInfo.processInfo.processIdentifier,
      let bundleIdentifier = application.bundleIdentifier,
      let profileID = ProfileAutomationPlanner.matchingProfileID(
        triggerKind: .application,
        value: bundleIdentifier,
        profiles: configManager.config.profiles
      )
    else { return }
    activateProfile(profileID)
  }

  func evaluateConnectedDisplayAutomation() {
    let displayIDs = DockDisplayManager.connectedDisplays.map {
      $0.id.uuidString
    }
    for displayID in displayIDs {
      if let profileID = ProfileAutomationPlanner.matchingProfileID(
        triggerKind: .display,
        value: displayID,
        profiles: configManager.config.profiles
      ) {
        if let fallback = displayAutomationFallback {
          displayAutomationFallback = (fallback.profileID, profileID)
        } else if profileID != configManager.config.activeProfileID {
          displayAutomationFallback = (configManager.config.activeProfileID, profileID)
        }
        isActivatingDisplayAutomation = true
        activateProfile(profileID)
        isActivatingDisplayAutomation = false
        return
      }
    }
    if let fallback = displayAutomationFallback {
      displayAutomationFallback = nil
      if configManager.config.activeProfileID == fallback.triggeredProfileID {
        activateProfile(fallback.profileID)
      }
    }
  }

  func chooseProfileAutomationApplication(for profileID: UUID) {
    let panel = NSOpenPanel()
    panel.title = "Choose an Application"
    panel.prompt = "Use Application"
    panel.allowedContentTypes = [.application]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    guard panel.runModal() == .OK,
      let url = panel.url,
      let bundle = Bundle(url: url),
      let bundleIdentifier = bundle.bundleIdentifier
    else { return }

    addProfileAutomationRule(
      ProfileAutomationRule(
        triggerKind: .application,
        value: bundleIdentifier,
        label: bundle.object(forInfoDictionaryKey: "CFBundleDisplayName")
          as? String
          ?? bundle.object(forInfoDictionaryKey: "CFBundleName")
          as? String
          ?? url.deletingPathExtension().lastPathComponent
      ),
      to: profileID
    )
  }

  func addProfileDisplayAutomation(
    _ displayID: UUID,
    to profileID: UUID
  ) {
    guard
      let display = DockDisplayManager.connectedDisplays.first(where: {
        $0.id == displayID
      })
    else { return }
    addProfileAutomationRule(
      ProfileAutomationRule(
        triggerKind: .display,
        value: display.id.uuidString,
        label: display.label
      ),
      to: profileID
    )
  }

  func addProfileAutomationRule(
    _ rule: ProfileAutomationRule,
    to profileID: UUID
  ) {
    guard
      let index = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      }),
      !configManager.config.profiles[index].automationRules.contains(where: {
        $0.triggerKind == rule.triggerKind
          && $0.value.caseInsensitiveCompare(rule.value) == .orderedSame
      })
    else { return }
    configManager.config.profiles[index].automationRules.append(rule)
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func setProfileAutomationEnabled(
    _ enabled: Bool,
    profileID: UUID,
    ruleID: UUID
  ) {
    guard
      let profileIndex = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      }),
      let ruleIndex = configManager.config.profiles[profileIndex]
        .automationRules.firstIndex(where: { $0.id == ruleID })
    else { return }
    configManager.config.profiles[profileIndex]
      .automationRules[ruleIndex].isEnabled = enabled
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func deleteProfileAutomation(
    profileID: UUID,
    ruleID: UUID
  ) {
    guard
      let profileIndex = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      })
    else { return }
    configManager.config.profiles[profileIndex].automationRules.removeAll {
      $0.id == ruleID
    }
    configManager.save()
    refreshPreferencesSnapshot()
  }

}
