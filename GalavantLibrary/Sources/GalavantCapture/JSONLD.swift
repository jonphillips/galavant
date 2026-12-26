import Foundation
import SwiftSoup

/// Parse the script as supplied before trying the legacy cleanup for invalid JSON.
enum JSONLD {
  static func parse(_ raw: String) -> Any? {
    if let value = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) {
      return decode(value)
    }
    let fallback = raw.replacingOccurrences(
      of: "[\u{201C}\u{201D}\u{2019}]", with: "", options: .regularExpression)
    guard let value = try? JSONSerialization.jsonObject(with: Data(fallback.utf8)) else { return nil }
    return decode(value)
  }

  private static func decode(_ value: Any) -> Any {
    switch value {
    case let string as String:
      // SwiftSoup also accepts some unterminated references in strict mode.
      // Protect literal ampersands so query parameters remain intact.
      let protected = string.replacingOccurrences(
        of: "&(?!#(?:[xX][0-9a-fA-F]+|[0-9]+);|[A-Za-z][A-Za-z0-9]*;)",
        with: "&amp;", options: .regularExpression)
      return (try? Entities.unescape(string: protected, strict: true)) ?? string
    case let array as [Any]:
      return array.map(decode)
    case let dictionary as [String: Any]:
      return dictionary.mapValues(decode)
    default:
      return value
    }
  }
}
