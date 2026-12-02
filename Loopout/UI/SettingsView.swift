import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var player: PlayerSettings
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Platform.allCases) { platform in
                    Section {
                        ForEach(FilterKey.keys(for: platform)) { key in
                            Toggle(isOn: binding(for: key)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(key.title)
                                    Text(key.detail)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Label("\(platform.title) — gizlenecekler", systemImage: platform.symbol)
                    }
                }

                Section {
                    Toggle("Loopout tam ekran oynatıcı", isOn: $player.nativePlayer)
                    Toggle("Yan çevirince tam ekran", isOn: $player.rotate)
                        .disabled(!player.nativePlayer)
                    Toggle("Mini oynatıcı", isOn: $player.miniPlayer)
                    Toggle("Uygulamadan çıkınca çalmaya devam et", isOn: $player.autoPiP)
                    Picker("Tercih edilen kalite", selection: $player.quality) {
                        ForEach(Quality.preferenceChoices, id: \.id) { choice in
                            Text(choice.label).tag(choice.id)
                        }
                    }
                } header: {
                    Label("Video oynatıcı", systemImage: "play.rectangle.on.rectangle")
                } footer: {
                    Text("Arka planda oynatmaya YouTube karar verir: hesabın izin veriyorsa (ör. Premium) " +
                         "uygulamadan çıkınca da çalmaya devam eder. YouTube videoyu kendisi durdurursa " +
                         "Loopout buna karışmaz.")
                }

                Section("Gizlilik") {
                    ForEach(AppInfo.privacySummary, id: \.self) { line in
                        Label(line, systemImage: "checkmark.shield")
                            .font(.callout)
                    }
                }

                Section("Hakkında") {
                    Text(AppInfo.disclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Link(destination: AppInfo.sourceURL) {
                        Label("Kaynak kod (MIT)", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    LabeledContent("Sürüm", value: AppInfo.version)
                }

                Section {
                    Button("Filtreleri varsayılana döndür", role: .destructive) { confirmReset = true }
                }
            }
            .navigationTitle("Ayarlar")
            .confirmationDialog("Tüm filtreler varsayılan değerlerine dönsün mü?",
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Varsayılana döndür", role: .destructive) { settings.resetToDefaults() }
            }
        }
    }

    private func binding(for key: FilterKey) -> Binding<Bool> {
        Binding(get: { settings[key] }, set: { settings[key] = $0 })
    }
}
