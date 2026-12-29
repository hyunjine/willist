import SwiftUI

/// 공유로 저장하는 화면. 지금은 닫기만 되는 자리표시자다.
struct ShareView: View {
    let close: () -> Void

    var body: some View {
        NavigationStack {
            Color(.systemBackground)
                .ignoresSafeArea()
                .glassNavigationTitle("링크 저장")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("닫기", systemImage: "xmark", action: close)
                    }
                }
        }
    }
}

#Preview {
    ShareView {}
}
