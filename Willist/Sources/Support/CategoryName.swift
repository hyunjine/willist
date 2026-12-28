import Foundation

/// 카테고리 이름 규칙. (구현: #3)
enum CategoryName {
    static let maxLength = 20

    /// 저장할 이름. 규칙에 맞지 않으면 nil.
    static func normalize(_ input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
