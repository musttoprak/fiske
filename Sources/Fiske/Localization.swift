import Foundation

private let prefersTurkish = Locale.preferredLanguages.first?.hasPrefix("tr") ?? false

/// Two languages, side by side at the call site: easy to read, impossible to forget one.
func L(_ english: String, _ turkish: String) -> String {
    prefersTurkish ? turkish : english
}
