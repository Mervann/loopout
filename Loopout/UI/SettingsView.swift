import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: FilterSettings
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
