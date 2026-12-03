import AppKit
import SwiftUI

extension DockPreferencesView {
  var profileHeader: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("PROFILE")
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)

      HStack(spacing: 7) {
        Menu {
          ForEach(store.profiles) { profile in
            Button {
              store.perform(.activateProfile(profile.id))
            } label: {
              if profile.id == store.activeProfileID {
                Label(profile.name, systemImage: "checkmark")
              } else {
                Text(profile.name)
              }
            }
          }

          Divider()

          Button {
            store.perform(.createProfile)
          } label: {
            Label("New Profile…", systemImage: "plus")
          }
        } label: {
          HStack(spacing: 8) {
            Image(systemName: "person.2.fill")
              .foregroundStyle(.secondary)
            Text(store.activeProfileName)
              .font(.headline)
              .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "chevron.up.chevron.down")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(.secondary)
          }
          .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .accessibilityLabel("Choose Profile")

        Menu {
          Button {
            store.perform(.renameActiveProfile)
          } label: {
            Label("Rename Profile…", systemImage: "pencil")
          }

          Divider()

          Button(role: .destructive) {
            store.perform(.deleteActiveProfile)
          } label: {
            Label("Delete Profile…", systemImage: "trash")
          }
          .disabled(!store.canDeleteActiveProfile)

          Divider()

          Button {
            store.perform(.exportConfiguration)
          } label: {
            Label("Export Configuration…", systemImage: "square.and.arrow.up")
          }

          Button {
            store.perform(.importConfiguration)
          } label: {
            Label("Import Configuration…", systemImage: "square.and.arrow.down")
          }
        } label: {
          Image(systemName: "ellipsis.circle")
            .font(.system(size: 15))
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Manage Current Profile")
        .accessibilityLabel("Manage Current Profile")
      }
    }
    .padding(.horizontal, 14)
    .padding(.top, 15)
    .padding(.bottom, 12)
  }

}
