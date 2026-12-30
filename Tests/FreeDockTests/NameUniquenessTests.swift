import Foundation
import Testing

@testable import FreeDock

@Suite("Unique names")
struct NameUniquenessTests {
  @Test("A free name is returned unchanged, a taken one is numbered")
  func baseAndCollision() {
    #expect(NameUniqueness.unique("Work", taken: ["Home"]) == "Work")
    #expect(NameUniqueness.unique("Copy", taken: ["Copy"]) == "Copy 2")
    #expect(
      NameUniqueness.unique("Copy", taken: ["copy", "Copy 2", "COPY 3"])
        == "Copy 4")
  }

  @Test("A numbered candidate starts where the caller asks")
  func numberedFrom() {
    #expect(
      NameUniqueness.unique("Dock", taken: ["Dock 1"], numberedFrom: 1)
        == "Dock 2")
    #expect(
      NameUniqueness.unique("Dock", taken: ["Dock 1", "Dock 2"], numberedFrom: 1)
        == "Dock 3")
    #expect(
      NameUniqueness.unique("Profile", taken: [], numberedFrom: 4)
        == "Profile 4")
  }

  @Test("Case and diacritics do not make a name unique")
  func diacriticInsensitive() {
    #expect(NameUniqueness.unique("Café", taken: ["cafe"]) == "Café 2")
    #expect(
      NameUniqueness.unique("Profile", taken: ["Cafe"], numberedFrom: 1)
        == "Profile 1")
    #expect(
      NameUniqueness.unique("Café", taken: ["CAFÉ"])
        == "Café 2")
  }

  @Test("Callers can supply their own normalisation")
  func customNormalisation() {
    #expect(
      NameUniqueness.unique(
        "Name",
        taken: ["name"],
        normalisation: { $0.lowercased() }
      ) == "Name 2")
    #expect(
      NameUniqueness.unique(
        "Café",
        taken: ["cafe"],
        normalisation: { $0.lowercased() }
      ) == "Café")
  }
}
