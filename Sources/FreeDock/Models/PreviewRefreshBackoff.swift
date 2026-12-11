import Foundation

/// Cadence for the hover preview's periodic window enumeration.
///
/// Every refresh tick calls `CGWindowListCopyWindowInfo` over all on-screen
/// windows, and that cost is paid whether the desktop changed or not: a preview
/// left open on a static desktop was enumerating ~0.67 times per second for a
/// list that never moved. The delay therefore starts at the interactive tick and
/// stretches out while the window set stays stable, then snaps back the instant
/// the set changes or a fresh preview opens.
///
/// Deliberately pure: no clock, no `Date`. The caller owns the sleeping, so the
/// schedule stays deterministic and testable.
struct PreviewRefreshBackoff: Equatable, Sendable {
  /// Ticks used before the cadence settles at its ceiling, in nanoseconds. The
  /// first two are the interactive tick so an opening preview still feels live.
  static let delays: [UInt64] = [
    1_500_000_000,
    1_500_000_000,
    3_000_000_000,
    6_000_000_000,
  ]

  private var index = 0

  /// Returns the delay to wait before the next enumeration and advances one step.
  mutating func nextDelayNanoseconds() -> UInt64 {
    let delay = Self.delays[min(index, Self.delays.count - 1)]
    index = min(index + 1, Self.delays.count - 1)
    return delay
  }

  /// Returns to the interactive tick. Called when the preview opens or its
  /// window set changes, because from the user's point of view the content is
  /// newly interesting and a slow poll would read as a stale panel.
  mutating func reset() {
    index = 0
  }
}
