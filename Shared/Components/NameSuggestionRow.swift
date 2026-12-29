import SwiftUI

/// 이름 칸 아래에 붙는 추천 이름 한 줄. 어디를 탭해도 `action` 이 불린다. Form · List 안에서 쓴다.
struct NameSuggestionRow: View {
    let name: String
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(alignment: isLargeText ? .firstTextBaseline : .center, spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.tint)
                // 손쉬운 사용 글자 크기에서는 이름이 거의 보이지 않아 "추천" 을 아래로 내린다.
                let layout = isLargeText
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    Text(name)
                        .foregroundStyle(.tint)
                        .lineLimit(isLargeText ? 3 : 1)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("추천")
                        // .secondary 는 버튼 안에서 옅은 파랑이 된다.
                        .foregroundStyle(Color(.secondaryLabel))
                        .fixedSize()
                }
            }
            .font(.body)
            .contentShape(.rect)
        }
        .accessibilityLabel("추천 이름, \(name)")
        .accessibilityHint("이름 칸에 넣어요")
    }

    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }
}

#Preview {
    Form {
        TextField("이름 (선택)", text: .constant(""))
        NameSuggestionRow(name: "에어포스 1 '07 로우 화이트") {}
        NameSuggestionRow(name: "무신사 스탠다드 릴렉스 핏 크루 넥 티셔츠 [화이트]") {}
    }
}
