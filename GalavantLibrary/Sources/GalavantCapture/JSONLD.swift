import Foundation
import SwiftSoup

/// Parse the script as supplied before trying the legacy cleanup for invalid JSON.
enum JSONLD {
  static func parse(_ raw: String) -> Any? {
    let fallback = raw.replacingOccurrences(
      of: "[\u{201C}\u{201D}\u{2019}]", with: "", options: .regularExpression)
    for candidate in [raw, fallback] {
      if let value = try? JSONSerialization.jsonObject(with: Data(candidate.utf8)) {
        return decode(value)
      }
    }
    return nil
  }

  private static func decode(_ value: Any) -> Any {
    switch value {
    case let string as String:
      return (try? Entities.unescape(string: string, strict: true)) ?? string
    case let array as [Any]:
      return array.map(decode)
    case let dictionary as [String: Any]:
      return dictionary.mapValues(decode)
    default:
      return value
    }
  }
}
