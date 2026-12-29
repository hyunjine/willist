import Foundation

/// 카테고리 이름 규칙.
enum CategoryName {
    static let maxLength = 20

    /// 앞뒤 공백을 뺀 1~20자 이름. 규칙에 맞지 않으면 nil.
    static func normalize(_ input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return (1...maxLength).contains(text.count) ? text : nil
    }
}
