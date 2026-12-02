import SwiftUI
import WebKit

/// Bir WebSession'ın WKWebView'ını SwiftUI'ya yerleştirir.
/// Web görünümü oturuma aittir; SwiftUI bu kabı yeniden oluştursa bile aynı
/// WKWebView taşınır, sayfa yeniden yüklenmez.
struct WebContainer: UIViewRepresentable {
    let session: WebSession

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .systemBackground
        let webView = session.webView
        webView.removeFromSuperview()
        webView.frame = container.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(webView)
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let webView = session.webView
        if webView.superview !== uiView {
            webView.removeFromSuperview()
            webView.frame = uiView.bounds
            uiView.addSubview(webView)
        }
    }
}
