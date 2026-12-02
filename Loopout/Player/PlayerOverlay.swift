import SwiftUI

/// Native tam ekran oynatıcı katmanı. Video, altta WKWebView'daki YouTube oynatıcısıdır;
/// bu katman yalnızca kontrolleri ve hareketleri sağlar. Reklam sırasında katman
/// çekilir ve YouTube'un kendi kontrolleri görünür (reklam atlatma yok).
///
/// Hareketler:
///  • tek dokunuş: kontrolleri göster/gizle
///  • sol/sağ kenara çift dokunuş: 10 sn geri/ileri (art arda dokunuşlar birikir)
///  • basılı tut: basılı tuttuğun sürece 2× hız
///  • iki parmakla aç/kıs: ekranı doldur / sığdır
///  • aşağı kaydır: tam ekrandan çık
struct PlayerOverlay: View {
    @ObservedObject var player: PlayerBridge

    @State private var controlsVisible = true
    @State private var hideTask: Task<Void, Never>?
    @State private var locked = false
    @State private var lockHintVisible = false
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0
    @State private var ripple: Ripple?
    @State private var rippleTask: Task<Void, Never>?
    @State private var holdingFast = false
    @State private var rateBeforeHold: Double = 1
    @State private var hud: String?
    @State private var hudTask: Task<Void, Never>?

    struct Ripple: Equatable {
        var forward: Bool
        var seconds: Int
        var tick = 0
    }

    private var s: PlayerState { player.state }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                gestureLayer(width: geo.size.width)

                if let ripple { rippleView(ripple, size: geo.size) }

                if s.ad {
                    adChrome
                } else if locked {
                    lockChrome
                } else if controlsVisible || scrubbing || s.paused {
                    controls
                        .transition(.opacity)
                }

                if holdingFast { fastPill.transition(.move(edge: .top).combined(with: .opacity)) }
                if let hud { hudView(hud).transition(.scale(scale: 0.9).combined(with: .opacity)) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.22), value: controlsVisible)
        .animation(.easeInOut(duration: 0.22), value: locked)
        .animation(.spring(duration: 0.25), value: holdingFast)
        .animation(.spring(duration: 0.25), value: hud)
        .onAppear { player.refreshInfo(); scheduleHide() }
        .onChange(of: s.paused) { _, _ in scheduleHide() }
        .onChange(of: controlsVisible) { _, visible in if visible { player.refreshInfo() } }
        .onDisappear { hideTask?.cancel(); rippleTask?.cancel(); hudTask?.cancel() }
    }

    // MARK: - Hareket katmanı

    private func gestureLayer(width: CGFloat) -> some View {
        Color.black.opacity(0.001)            // dokunulabilir ama görünmez
            .contentShape(Rectangle())
            .gesture(taps(width: width))
            .simultaneousGesture(holdForSpeed)
            .simultaneousGesture(swipeDownToExit)
            .simultaneousGesture(pinchToFill)
            .allowsHitTesting(!s.ad)          // reklamda YouTube'un kendi kontrolleri çalışsın
    }

    private func taps(width: CGFloat) -> some Gesture {
        SpatialTapGesture(count: 2)
            .onEnded { e in
                guard !locked, !s.ad else { return }
                let x = e.location.x
                if x < width * 0.4 { doubleTapSeek(forward: false) }
                else if x > width * 0.6 { doubleTapSeek(forward: true) }
                else { player.togglePlay(); Haptics.tap() }
            }
            .exclusively(before: SpatialTapGesture(count: 1).onEnded { _ in
                if locked { flashLockHint() } else { toggleControls() }
            })
    }

    private var holdForSpeed: some Gesture {
        LongPressGesture(minimumDuration: 0.45)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, _) = value, !holdingFast,
                      !locked, !s.ad, !s.paused, !s.live else { return }
                holdingFast = true
                rateBeforeHold = s.rate
                player.setRate(2)
                Haptics.tap(.medium)
            }
            .onEnded { _ in
                guard holdingFast else { return }
                holdingFast = false
                player.setRate(rateBeforeHold)
            }
    }

    private var swipeDownToExit: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { v in
                guard !locked, !holdingFast,
                      v.translation.height > 90,
                      abs(v.translation.height) > abs(v.translation.width) * 1.5 else { return }
                player.exitFullscreen()
            }
    }

    private var pinchToFill: some Gesture {
        MagnifyGesture()
            .onEnded { v in
                guard !locked else { return }
                if v.magnification > 1.08, !player.fill {
                    player.setFill(true); showHUD("Ekranı doldur"); Haptics.tap()
                } else if v.magnification < 0.92, player.fill {
                    player.setFill(false); showHUD("Sığdır"); Haptics.tap()
                }
            }
    }

    // MARK: - Kontroller

    private var controls: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: .black.opacity(0.7), location: 0),
                .init(color: .clear, location: 0.3),
                .init(color: .clear, location: 0.6),
                .init(color: .black.opacity(0.8), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomBar
            }
            .padding(.horizontal, 56)   // çentik / Dynamic Island payı
            .padding(.top, 18)
            .padding(.bottom, 20)

            centerControls
        }
        .foregroundStyle(.white)
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 14) {
            GlassButton(symbol: "chevron.down", label: "Tam ekrandan çık") { player.exitFullscreen() }

            VStack(alignment: .leading, spacing: 2) {
                Text(s.title.isEmpty ? " " : s.title)
                    .font(.system(.headline, design: .rounded))
                    .lineLimit(1)
                if !s.author.isEmpty {
                    Text(s.author)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 12)

            if let badge = Quality.badge(player.info.quality) {
                Text(badge)
                    .font(.caption2.weight(.heavy))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 5))
            }

            if player.info.captionsAvailable {
                GlassButton(symbol: player.info.captionsOn ? "captions.bubble.fill" : "captions.bubble",
                            label: "Altyazı") {
                    player.toggleCaptions()
                    showHUD(player.info.captionsOn ? "Altyazı kapalı" : "Altyazı açık")
                    interact()
                }
            }

            GlassButton(symbol: "airplayvideo", label: "AirPlay") { player.showAirPlay(); interact() }

            settingsMenu
        }
    }

    private var settingsMenu: some View {
        Menu {
            Section("Kalite") {
                Picker("Kalite", selection: Binding(
                    get: { player.info.quality },
                    set: { player.setQuality($0); showHUD(Quality.label($0)) })) {
                    ForEach(player.info.qualities, id: \.self) { q in
                        Text(Quality.label(q)).tag(q)
                    }
                }
            }
            Section("Oynatma hızı") {
                Picker("Hız", selection: Binding(
                    get: { s.rate },
                    set: { player.setRate($0); showHUD(Self.rateLabel($0)) })) {
                    ForEach(player.info.rates, id: \.self) { r in
                        Text(Self.rateLabel(r)).tag(r)
                    }
                }
            }
            Section {
                Button {
                    player.setFill(!player.fill)
                    showHUD(player.fill ? "Ekranı doldur" : "Sığdır")
                } label: {
                    Label(player.fill ? "Sığdır" : "Ekranı doldur",
                          systemImage: player.fill ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                }
                Button { lock() } label: { Label("Ekranı kilitle", systemImage: "lock") }
            }
        } label: {
            GlassIcon(symbol: "gearshape")
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Oynatıcı ayarları")
    }

    private var centerControls: some View {
        HStack(spacing: 64) {
            CircleControl(symbol: "gobackward.10", size: 30, diameter: 60) {
                player.seek(by: -10); Haptics.tap(); interact()
            }
            .disabled(s.live)
            .opacity(s.live ? 0.3 : 1)

            Button {
                player.togglePlay(); Haptics.tap(); interact()
            } label: {
                ZStack {
                    if s.waiting && !s.paused {
                        ProgressView().controlSize(.large).tint(.white)
                    } else {
                        Image(systemName: s.paused ? "play.fill" : "pause.fill")
                            .font(.system(size: 34, weight: .semibold))
                            .contentTransition(.symbolEffect(.replace.downUp))
                    }
                }
                .frame(width: 84, height: 84)
                .glassCircle()
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(s.paused ? "Oynat" : "Duraklat")

            CircleControl(symbol: "goforward.10", size: 30, diameter: 60) {
                player.seek(by: 10); Haptics.tap(); interact()
            }
            .disabled(s.live)
            .opacity(s.live ? 0.3 : 1)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if !s.live {
                Scrubber(time: s.time, duration: s.duration, buffered: s.buffered,
                         scrubbing: $scrubbing, value: $scrubValue) { t in
                    player.seek(to: t)
                    interact()
                }
            }
            HStack(spacing: 18) {
                if s.live {
                    Label("CANLI", systemImage: "dot.radiowaves.left.and.right")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.red, in: Capsule())
                } else {
                    Text("\(Self.time(scrubbing ? scrubValue : s.time)) / \(Self.time(s.duration))")
                        .font(.system(.subheadline, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.9))
                }
                if s.rate != 1 {
                    Text(Self.rateLabel(s.rate))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.white.opacity(0.18), in: Capsule())
                }
                Spacer()
                PlainIcon(symbol: player.fill ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                          label: player.fill ? "Sığdır" : "Ekranı doldur") {
                    player.setFill(!player.fill)
                    showHUD(player.fill ? "Ekranı doldur" : "Sığdır")
                    interact()
                }
                PlainIcon(symbol: "pip.enter", label: "Resim içinde resim") {
                    if s.pipAllowed { player.togglePiP() }
                    else { showHUD("Resim içinde Resim bu oynatıcıda desteklenmiyor") }
                    interact()
                }
                .opacity(s.pipAllowed ? 1 : 0.35)
                PlainIcon(symbol: "lock", label: "Ekranı kilitle") { lock() }
            }
        }
    }

    // MARK: - Durum katmanları

    private var adChrome: some View {
        VStack {
            HStack(spacing: 10) {
                GlassButton(symbol: "chevron.down", label: "Tam ekrandan çık") { player.exitFullscreen() }
                Text("Reklam")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.yellow.opacity(0.9), in: Capsule())
                    .foregroundStyle(.black)
                Spacer()
            }
            Spacer()
        }
        .padding(.horizontal, 56).padding(.top, 18)
    }

    private var lockChrome: some View {
        VStack {
            if lockHintVisible {
                Button {
                    locked = false
                    showHUD("Kilit açıldı")
                    Haptics.tap(.medium)
                    interact()
                } label: {
                    Label("Kilidi aç", systemImage: "lock.open.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .glassCapsule()
                }
                .foregroundStyle(.white)
                .padding(.top, 24)
                .transition(.opacity)
            }
            Spacer()
        }
    }

    private var fastPill: some View {
        VStack {
            Label("2× hız", systemImage: "forward.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .glassCapsule()
                .foregroundStyle(.white)
                .padding(.top, 22)
            Spacer()
        }
        .allowsHitTesting(false)
    }

    private func hudView(_ text: String) -> some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .padding(.horizontal, 16).padding(.vertical, 10)
            .glassCapsule()
            .foregroundStyle(.white)
            .allowsHitTesting(false)
    }

    private func rippleView(_ r: Ripple, size: CGSize) -> some View {
        HStack {
            if r.forward { Spacer() }
            ZStack {
                Ellipse()
                    .fill(.white.opacity(0.12))
                    .frame(width: size.width * 0.42, height: size.height * 1.4)
                    .offset(x: r.forward ? size.width * 0.12 : -size.width * 0.12)
                VStack(spacing: 6) {
                    Image(systemName: r.forward ? "forward.fill" : "backward.fill")
                        .font(.title2)
                        .symbolEffect(.bounce, value: r.tick)
                    Text("\(r.seconds) sn")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
            }
            .frame(width: size.width * 0.32)
            if !r.forward { Spacer() }
        }
        .clipped()
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    // MARK: - Davranış

    private func toggleControls() {
        controlsVisible.toggle()
        if controlsVisible { scheduleHide() }
    }

    private func interact() {
        controlsVisible = true
        scheduleHide()
    }

    private func scheduleHide() {
        hideTask?.cancel()
        guard !s.paused else { return }
        hideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.2))
            guard !Task.isCancelled, !scrubbing, !s.paused else { return }
            controlsVisible = false
        }
    }

    private func doubleTapSeek(forward: Bool) {
        player.seek(by: forward ? 10 : -10)
        Haptics.tap()
        if var r = ripple, r.forward == forward {
            r.seconds += 10; r.tick += 1
            ripple = r
        } else {
            withAnimation(.easeOut(duration: 0.15)) { ripple = Ripple(forward: forward, seconds: 10) }
        }
        rippleTask?.cancel()
        rippleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { ripple = nil }
        }
    }

    private func lock() {
        locked = true
        lockHintVisible = false
        controlsVisible = false
        showHUD("Ekran kilitlendi — açmak için dokun")
        Haptics.tap(.medium)
    }

    private func flashLockHint() {
        lockHintVisible = true
        hideTask?.cancel()
        hideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation { lockHintVisible = false }
        }
    }

    private func showHUD(_ text: String) {
        hud = text
        hudTask?.cancel()
        hudTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            hud = nil
        }
    }

    // MARK: - Biçimlendirme

    static func time(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "0:00" }
        let total = Int(t.rounded(.down))
        let h = total / 3600, m = (total % 3600) / 60, sec = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    static func rateLabel(_ r: Double) -> String {
        if r == 1 { return "Normal" }
        let s = r.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", r) : String(format: "%g", r)
        return s.replacingOccurrences(of: ".", with: ",") + "×"
    }
}

// MARK: - Zaman çubuğu

struct Scrubber: View {
    let time: Double
    let duration: Double
    let buffered: Double
    @Binding var scrubbing: Bool
    @Binding var value: Double
    var onCommit: (Double) -> Void

    var body: some View {
        GeometryReader { g in
            let w = max(g.size.width, 1)
            let shown = scrubbing ? value : time
            let p = duration > 0 ? min(max(shown / duration, 0), 1) : 0
            let bp = duration > 0 ? min(max(buffered / duration, 0), 1) : 0
            let barHeight: CGFloat = scrubbing ? 8 : 4
            let knob: CGFloat = scrubbing ? 20 : 13

            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.22))
                Capsule().fill(.white.opacity(0.4)).frame(width: w * bp)
                Capsule().fill(Color.accentColor).frame(width: w * p)
            }
            .frame(height: barHeight)
            .overlay(alignment: .leading) {
                Circle()
                    .fill(.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.35), radius: 3)
                    .offset(x: w * p - knob / 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay(alignment: .topLeading) {
                if scrubbing {
                    Text(PlayerOverlay.time(value))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .glassCapsule()
                        .fixedSize()
                        .offset(x: min(max(w * p - 32, 0), w - 64), y: -34)
                        .transition(.opacity)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        if !scrubbing { scrubbing = true; Haptics.tap() }
                        value = min(max(v.location.x / w, 0), 1) * duration
                    }
                    .onEnded { _ in
                        onCommit(value)
                        scrubbing = false
                    }
            )
        }
        .frame(height: 30)
        .animation(.spring(duration: 0.2), value: scrubbing)
        .accessibilityElement()
        .accessibilityLabel("Zaman çubuğu")
        .accessibilityValue(PlayerOverlay.time(time))
    }
}

// MARK: - Düğme stilleri

struct GlassIcon: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .frame(width: 40, height: 40)
            .glassCircle()
            .foregroundStyle(.white)
            .contentShape(Circle())
    }
}

extension View {
    /// iOS 26+: Liquid Glass; öncesinde ince materyal.
    @ViewBuilder func glassCircle() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: Circle())
        } else {
            self.background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.12)))
        }
    }

    @ViewBuilder func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

struct GlassButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { GlassIcon(symbol: symbol) }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(label)
    }
}

struct PlainIcon: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(label)
    }
}

struct CircleControl: View {
    let symbol: String
    let size: CGFloat
    let diameter: CGFloat
    let action: () -> Void
    @State private var bounce = 0
    var body: some View {
        Button {
            bounce += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .symbolEffect(.bounce, value: bounce)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(duration: 0.18), value: configuration.isPressed)
    }
}
