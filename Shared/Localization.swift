import Foundation

/// A translated string. Every user-facing text built in code goes through here, so the
/// String Catalog (`App/Localizable.xcstrings`) can supply the translation.
func localized(_ key: String.LocalizationValue) -> String {
    String(localized: key)
}
