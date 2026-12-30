import SwiftUI
import UIKit

/// 공유 확장의 진입점. SwiftUI 화면을 띄우고, 저장하거나 닫으면 보던 앱으로 돌아간다.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        let host = UIHostingController(rootView: ShareView(
            model: ShareSaveModel(),
            loadContent: { await SharedContent.load(from: items) },
            // 취소(cancelRequest)로 닫으면 보던 화면이 아니라 공유 목록으로 돌아간다.
            close: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }
        ))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}
