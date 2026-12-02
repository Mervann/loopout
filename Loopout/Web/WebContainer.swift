import SwiftUI
import WebKit

/// Bir WebSession'ın WKWebView'ını SwiftUI'ya yerleştirir.
///
/// Web görünümü oturuma aittir; SwiftUI bu kabı yeniden oluştursa bile aynı WKWebView
/// taşınır, sayfa yeniden yüklenmez. Kap bir view controller'dır: web görünümünün
/// kaydırma görünümünü sisteme "içerik kaydırma görünümü" olarak bildirir; böylece iOS,
/// aşağı kaydırınca sekme çubuğunu küçültebilir.
struct WebContainer: UIViewControllerRepresentable {
    let session: WebSession

    func makeUIViewController(context: Context) -> WebContainerController {
        WebContainerController(webView: session.webView)
    }

    func updateUIViewController(_ controller: WebContainerController, context: Context) {
        controller.attach()
    }
}

final class WebContainerController: UIViewController {
    private let webView: WKWebView

    init(webView: WKWebView) {
        self.webView = webView
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) kullanılmaz") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        attach()
    }

    func attach() {
        guard isViewLoaded, webView.superview !== view else { return }
        webView.removeFromSuperview()
        webView.frame = view.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(webView)
        setContentScrollView(webView.scrollView, for: .bottom)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        attach()
        setContentScrollView(webView.scrollView, for: .bottom)
    }
}
