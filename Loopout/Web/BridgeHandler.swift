import WebKit

/// JS → Swift köprüsü. Saldırı yüzeyini en aza indirmek için bilerek dar tutuldu:
///
/// 1. Yalnızca "loopout" içerik dünyasına kayıtlıdır (bkz. WebSession.world).
///    Sitenin kendi JavaScript'i bu köprüyü göremez; yalnızca engine.js mesaj gönderebilir.
/// 2. Kabul edilen TEK mesaj tam olarak `{"type": "haptic"}` biçimindedir.
///    Fazladan alan, başka tür, başka veri tipi → sessizce yok sayılır.
/// 3. Mesaj ana çerçeveden ve platformun kendi alan adından gelmelidir.
/// 4. Hız sınırı: 80 ms'de en fazla bir titreşim.
/// 5. Köprü hiçbir veri döndürmez, dosya/ağ/ayar erişimi yoktur.
final class BridgeHandler: NSObject, WKScriptMessageHandler {
    private weak var owner: WebSession?
    private var lastHaptic = Date.distantPast

    init(owner: WebSession) {
        self.owner = owner
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            guard let owner,
                  message.frameInfo.isMainFrame,
                  owner.isInternal(message.frameInfo.securityOrigin.host),
                  Self.isHapticMessage(message.body) else { return }

            let now = Date()
            guard now.timeIntervalSince(lastHaptic) > 0.08 else { return }
            lastHaptic = now
            owner.haptic()
        }
    }

    /// Mesaj biçimi doğrulaması (birim testinde de kullanılabilir).
    static func isHapticMessage(_ body: Any) -> Bool {
        guard let dict = body as? [String: Any],
              dict.count == 1,
              let type = dict["type"] as? String else { return false }
        return type == "haptic"
    }
}
