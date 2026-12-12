import Testing

@testable import FreeDock

/// The hover preview used to re-enumerate every on-screen window on a fixed
/// 1.5 s timer for as long as it was open. A static preview should decay to a
/// slow check; a preview that is actually changing must stay live.
@Suite("Preview refresh backoff")
struct PreviewRefreshBackoffTests {
  private let live: UInt64 = 1_500_000_000

  @Test("A fresh preview polls at the live cadence twice")
  func startsLive() {
    var backoff = PreviewRefreshBackoff()

    #expect(backoff.nextDelayNanoseconds() == live)
    #expect(backoff.nextDelayNanoseconds() == live)
  }

  @Test("Unchanged ticks double up to a ceiling and stay there")
  func decaysToCeiling() {
    var backoff = PreviewRefreshBackoff()
    let delays = (0..<7).map { _ in backoff.nextDelayNanoseconds() }

    #expect(
      delays == [
        live, live, 3_000_000_000, 6_000_000_000, 6_000_000_000, 6_000_000_000,
        6_000_000_000,
      ])
  }

  @Test("A change resets the cadence to live")
  func resetRestoresLiveCadence() {
    var backoff = PreviewRefreshBackoff()
    for _ in 0..<5 { _ = backoff.nextDelayNanoseconds() }

    backoff.reset()

    #expect(backoff.nextDelayNanoseconds() == live)
    #expect(backoff.nextDelayNanoseconds() == live)
  }

  @Test("The delay never shrinks on its own")
  func delaysNeverShrink() {
    var backoff = PreviewRefreshBackoff()
    var previous: UInt64 = 0
    for _ in 0..<10 {
      let next = backoff.nextDelayNanoseconds()
      #expect(next >= previous)
      previous = next
    }
  }
}
