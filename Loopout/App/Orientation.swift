import UIKit

/// Uygulama normalde dik kalır; yalnızca native tam ekran oynatıcı açıkken yataya döner.
final class AppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var orientationLock: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        MainActor.assumeIsolated { Self.orientationLock }
    }
}

@MainActor
enum Orientation {
    /// İzin verilen yönleri değiştirir ve sistemden tercih edilen yöne dönmesini ister.
    static func set(allowed: UIInterfaceOrientationMask, prefer: UIInterfaceOrientationMask) {
        AppDelegate.orientationLock = allowed
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        for window in scene.windows {
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: prefer)) { _ in }
    }

    /// Cihaz yatay tutuluyorsa ekranın ona uygun yatay yönü (cihaz sola = arayüz sağa).
    static func landscapeMatching(_ device: UIDeviceOrientation) -> UIInterfaceOrientationMask {
        device == .landscapeRight ? .landscapeLeft : .landscapeRight
    }
}
