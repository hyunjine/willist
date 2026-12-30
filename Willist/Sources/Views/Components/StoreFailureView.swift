import SwiftUI

/// 저장소를 열거나 옮기지 못했을 때. 빈 목록으로 오해하지 않도록 목록 대신 보여 준다.
struct StoreFailureView: View {
    let retry: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private var content: some View {
        EmptyStateView(
            systemImage: "exclamationmark.triangle",
            title: "목록을 불러오지 못했어요",
            description: "저장해 둔 링크는 지우지 않았어요. 기기의 저장 공간을 확인하고 다시 시도해 주세요.",
            buttonTitle: "다시 시도",
            action: retry
        )
    }
}

#Preview {
    StoreFailureView {}
}
