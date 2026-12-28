import SwiftUI

/// 구입 체크 원 (22pt). `hitInsets` 만큼 바깥까지 탭을 받는다.
struct CheckCircle: View {
    let isOn: Bool
    var hitInsets = EdgeInsets(top: 11, leading: 11, bottom: 11, trailing: 11)
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 22

    var body: some View {
        Button(action: action) {
            symbol
                .frame(width: size, height: size)
                .padding(hitInsets)
                .frame(minWidth: 44, minHeight: 44, maxHeight: .infinity, alignment: .top)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("구입 체크")
        .accessibilityValue(isOn ? "구입 완료" : "구입 예정")
        .accessibilityAddTraits(.isToggle)
    }

    @ViewBuilder private var symbol: some View {
        if isOn {
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, .blue)
        } else {
            Image(systemName: "circle")
                .resizable()
                .foregroundStyle(Color(.tertiaryLabel))
        }
    }
}

#Preview {
    HStack {
        CheckCircle(isOn: false) {}
        CheckCircle(isOn: true) {}
    }
    .fixedSize()
}
