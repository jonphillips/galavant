import Foundation

/// Parse the script as supplied before trying the legacy cleanup for invalid JSON.
enum JSONLD {
  static func parse(_ raw: String) -> Any? {
    let fallback = raw.replacingOccurrences(
      of: "[\u{201C}\u{201D}\u{2019}]", with: "", options: .regularExpression)
    for candidate in [raw, fallback] {
      if let value = try? JSONSerialization.jsonObject(with: Data(candidate.utf8)) {
        return value
      }
    }
    return nil
  }

}
