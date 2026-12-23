import Foundation

extension String {
  /// The string with "s" appended unless `count` is one.
  func pluralised(_ count: Int) -> String {
    count == 1 ? self : self + "s"
  }

  /// `self` for a count of one, `plural` otherwise: verb agreement beside a
  /// count ("1 app is" / "2 apps are").
  func agreeing(_ count: Int, plural: String) -> String {
    count == 1 ? self : plural
  }
}
