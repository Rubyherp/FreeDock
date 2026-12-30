import Foundation
import Testing

@testable import FreeDock

@Suite("String pluralisation")
struct PluralisationTests {
  @Test("A noun takes an s for every count but one")
  func nounPluralisation() {
    #expect("app".pluralised(0) == "apps")
    #expect("app".pluralised(1) == "app")
    #expect("app".pluralised(2) == "apps")
    #expect("dock".pluralised(-1) == "docks")
  }

  @Test("A verb agrees with the count beside it")
  func verbAgreement() {
    #expect("is".agreeing(1, plural: "are") == "is")
    #expect("is".agreeing(3, plural: "are") == "are")
    #expect("was".agreeing(1, plural: "were") == "was")
    #expect("was".agreeing(2, plural: "were") == "were")
  }
}
