import SafariServices
import SwiftUI

/// 앱 안에서 링크를 여는 브라우저.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    /// SFSafariViewController 는 http(s) 가 아닌 주소를 받으면 크래시가 난다. 띄우기 전에 확인한다.
    static func canOpen(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased())
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
