import AppKit
import SwiftUI

/// A dock item's icon outside the dock itself (the settings list and the live
/// preview). Resolves once per item into `@State` so a view body pass never
/// reads LaunchServices or the filesystem.
struct DockItemIconView: View {
  let item: DockItem
  let size: CGFloat

  @State private var icon: NSImage?

  var body: some View {
    Group {
      if let icon {
        Image(nsImage: icon).resizable()
      } else {
        Image(systemName: "square.dashed")
          .resizable()
          .foregroundStyle(.secondary)
      }
    }
    .frame(width: size, height: size)
    .task(id: item) {
      icon = DockItemPresentation.resolve(item).icon
    }
  }
}
