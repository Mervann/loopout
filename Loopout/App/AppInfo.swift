import Foundation

/// Uygulama hakkında sabit metinler. Ayarlar ekranı ve README aynı ifadeleri kullanır.
enum AppInfo {
    static let name = "Loopout"

    /// Kaynak kod bağlantısı — GitHub kullanıcı adınla güncelle (tek yer).
    static let sourceURL = URL(string: "https://github.com/KULLANICI_ADI/loopout")!

    static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }

    static let disclaimer =
        "Loopout; Meta, Instagram, Google veya YouTube ile bağlantılı değildir; onların onayını almamıştır. " +
        "Uygulama yalnızca senin cihazında, senin oturumunda, sitelerin mobil web sürümünün görünümünü değiştirir."

    static let privacySummary = [
        "Sunucu, analitik, çökme raporu ya da üçüncü parti SDK yok.",
        "Şifren doğrudan platformun kendi sayfasına gider; uygulama okumaz, saklamaz.",
        "Filtre ayarları yalnızca bu cihazda tutulur.",
        "Ağ trafiği yalnızca açtığın siteler ve onların içerik sunucularıdır.",
        "API, veri çekme, otomatik beğeni/takip/yorum ya da reklam engelleme yok.",
        "Arka planda oynatma ve Resim içinde Resim'e platform karar verir; Loopout bu kısıtı aşmaz."
    ]
}
