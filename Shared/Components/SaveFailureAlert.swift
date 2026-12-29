import SwiftUI

extension View {
    /// 저장하지 못했을 때의 안내.
    func saveFailureAlert(isPresented: Binding<Bool>) -> some View {
        alert("저장하지 못했어요", isPresented: isPresented) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠시 후 다시 시도해 주세요.")
        }
    }
}
