import SwiftUI

/// Uygulamanın işareti: sönümlenip düz bir çizgiye dönüşen ve bir noktada duran dalga.
/// "Sonsuz kaydırma döngüsünden çık" fikri. İkon da aynı geometriden üretildi
/// (scripts/make_icon.py).
struct LoopoutMark: View {
    var lineColor: Color = Color("MarkLine")

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let ox = (geo.size.width - w) / 2
            let oy = (geo.size.height - w) / 2
            let p = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * w, y: oy + y * w) }

            ZStack {
                Path { path in
                    path.move(to: p(0.12, 0.50))
                    path.addCurve(to: p(0.30, 0.50), control1: p(0.17, 0.30), control2: p(0.25, 0.30))
                    path.addCurve(to: p(0.46, 0.50), control1: p(0.35, 0.62), control2: p(0.41, 0.62))
                    path.addCurve(to: p(0.60, 0.50), control1: p(0.50, 0.45), control2: p(0.56, 0.45))
                    path.addLine(to: p(0.70, 0.50))
                }
                .stroke(lineColor, style: StrokeStyle(lineWidth: 0.055 * w, lineCap: .round, lineJoin: .round))

                Circle()
                    .fill(lineColor)
                    .frame(width: 0.11 * w, height: 0.11 * w)
                    .position(p(0.82, 0.50))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Açılışta beyaz ekran yerine gösterilen sade perde.
struct SplashView: View {
    var body: some View {
        ZStack {
            Color("SplashBackground").ignoresSafeArea()
            VStack(spacing: 18) {
                LoopoutMark()
                    .frame(width: 120, height: 120)
                Text(AppInfo.name)
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                    .foregroundStyle(Color("MarkLine"))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(AppInfo.name) açılıyor")
    }
}

#Preview {
    SplashView()
}
