import AppKit
import FiskeCore
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case gestures, scrolling, general

    var id: Self { self }
    var title: String {
        switch self {
        case .gestures: return L("Gestures", "Hareketler")
        case .scrolling: return L("Scrolling", "Kaydırma")
        case .general: return L("General", "Genel")
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State var tab = SettingsTab.gestures

    var body: some View {
        HStack(spacing: 0) {
            MousePanel(model: model)
                .frame(width: 270)
                .frame(maxHeight: .infinity)
                .background(.background.secondary)
            Divider()
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    ForEach(SettingsTab.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .padding(.top, 16)

                switch tab {
                case .gestures: GesturesTab(model: model)
                case .scrolling: ScrollingTab(settings: $model.settings)
                case .general: GeneralTab(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 800, minHeight: 600)
        .tint(.fiske)
    }
}

/// Always visible: what the mouse feels right now.
private struct MousePanel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            MouseSurface(contacts: model.contacts)
                .frame(width: 168)
                .opacity(model.isConnected ? 1 : 0.4)
            VStack(spacing: 4) {
                lastGesture.font(.title3.weight(.semibold))
                status.foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            if !model.isTrusted { permission }
        }
        .padding(20)
    }

    private var lastGesture: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            if let last = model.recognised, timeline.date.timeIntervalSince(last.date) < 3 {
                Text(last.gesture.title).foregroundStyle(Color.fiske)
            } else {
                Text(model.isConnected ? L("Touch your mouse", "Farene dokun") : L("No Magic Mouse", "Magic Mouse yok"))
            }
        }
    }

    private var status: some View {
        Group {
            if !model.isConnected {
                Text(L("Turn it on or connect it in Bluetooth settings.", "Aç ya da Bluetooth ayarlarından bağla."))
            } else if let battery = model.battery {
                Text(L("Connected, battery \(battery)%", "Bağlı, pil %\(battery)"))
            } else {
                Text(L("Connected", "Bağlı"))
            }
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("One permission needed", "Bir izin gerekiyor")).font(.headline)
            Text(L("macOS only lets apps click and scroll for you with Accessibility access.",
                   "macOS, uygulamaların tıklama ve kaydırma yapmasına yalnızca Erişilebilirlik izniyle izin verir."))
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(L("Open Accessibility Settings", "Erişilebilirlik ayarlarını aç")) { model.requestPermission() }
                .buttonStyle(.borderedProminent)
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct GesturesTab: View {
    @ObservedObject var model: AppModel
    /// nil means all apps.
    @State private var selected: String?

    private var profileIndex: Int? { model.settings.profiles.firstIndex { $0.bundleID == selected } }

    var body: some View {
        Form {
            Section {
                LabeledContent(L("Settings for", "Nerede geçerli")) { scopeMenu }
                if let index = profileIndex {
                    Toggle(L("Pause Fiske in this app", "Bu uygulamada Fiske’yi duraklat"),
                           isOn: $model.settings.profiles[index].paused)
                    Button(L("Remove these settings", "Bu ayarları kaldır"), role: .destructive) {
                        model.settings.profiles.remove(at: index)
                        selected = nil
                    }
                }
            }
            if profileIndex.map({ !model.settings.profiles[$0].paused }) ?? true {
                Section(L("Three-finger swipe", "Üç parmakla kaydırma")) {
                    rows([.threeFingerSwipeLeft, .threeFingerSwipeRight, .threeFingerSwipeUp, .threeFingerSwipeDown])
                }
                Section(L("Tap", "Dokunma")) { rows([.threeFingerTap, .twoFingerTap, .oneFingerTap]) }
                Section {
                    rows([.twoFingerClick, .threeFingerClick])
                } header: {
                    Text(L("Click", "Tıklama"))
                } footer: {
                    Text(L("Fingers resting on the mouse count too. If you hold it with two or three fingers, leave these off.",
                           "Farenin üstünde duran parmaklar da sayılır. Fareyi iki ya da üç parmakla tutuyorsan bunları kapalı bırak."))
                        .footnoteStyle()
                }
            }
            if selected == nil {
                Section {
                    Slider(value: $model.settings.sensitivity, in: 0...1) {
                        Text(L("Sensitivity", "Hassasiyet"))
                    } minimumValueLabel: {
                        Text(L("Low", "Az"))
                    } maximumValueLabel: {
                        Text(L("High", "Çok"))
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var scopeMenu: some View {
        Menu {
            Button(L("All apps", "Tüm uygulamalar")) { selected = nil }
            Divider()
            ForEach(model.settings.profiles) { profile in
                Button(profile.name) { selected = profile.bundleID }
            }
            Button(L("Add an app…", "Uygulama ekle…"), action: addApp)
        } label: {
            Text(profileIndex.map { model.settings.profiles[$0].name } ?? L("All apps", "Tüm uygulamalar"))
        }
        .fixedSize()
    }

    private func rows(_ gestures: [MouseGesture]) -> some View {
        ForEach(gestures) { gesture in
            HStack(spacing: 12) {
                GestureGlyph(gesture: gesture)
                Text(gesture.title)
                Spacer()
                picker(gesture)
            }
        }
    }

    @ViewBuilder
    private func picker(_ gesture: MouseGesture) -> some View {
        let shared = model.settings.gestures[gesture] ?? .none
        if let index = profileIndex {
            let own = model.settings.profiles[index].overrides[gesture]
            ActionPicker(title: gesture.title, action: own ?? shared,
                         inherit: { model.settings.profiles[index].overrides[gesture] = nil },
                         isInherited: own == nil) { model.settings.profiles[index].overrides[gesture] = $0 }
        } else {
            ActionPicker(title: gesture.title, action: shared) { model.settings.gestures[gesture] = $0 }
        }
    }

    private func addApp() {
        guard let url = chooseApplication(), let id = Bundle(url: url)?.bundleIdentifier else { return }
        if model.settings.profile(for: id) == nil {
            model.settings.profiles.append(AppProfile(bundleID: id, name: url.deletingPathExtension().lastPathComponent))
        }
        selected = id
    }
}

private struct ScrollingTab: View {
    @Binding var settings: FiskeSettings

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $settings.reverseScroll) {
                    Text(L("Reverse direction on the mouse", "Farede yönü ters çevir"))
                    Text(L("The trackpad keeps its own direction.", "Trackpad kendi yönünde kalır."))
                }
                Slider(value: $settings.scrollSpeed, in: FiskeSettings.speedRange, step: 0.25) {
                    Text(L("Speed", "Hız"))
                } minimumValueLabel: {
                    Text(verbatim: "").foregroundStyle(.secondary).frame(width: 0, alignment: .leading)
                } maximumValueLabel: {
                    Text(settings.scrollSpeed.formatted(.number.precision(.fractionLength(0...2))) + "×")
                        .monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                }
            }
            Section {
                modePicker("⌥ Option", $settings.optionScroll)
                modePicker("⌃ Control", $settings.controlScroll)
                modePicker("⌘ Command", $settings.commandScroll)
            } header: {
                Text(L("Scroll while holding a key", "Bir tuşu basılı tutarak kaydır"))
            } footer: {
                Text(L("Slide up for more, down for less.", "Yukarı kaydırınca artar, aşağı kaydırınca azalır."))
                    .footnoteStyle()
            }
        }
        .formStyle(.grouped)
    }

    private func modePicker(_ title: String, _ mode: Binding<ScrollMode>) -> some View {
        Picker(title, selection: mode) {
            ForEach(ScrollMode.allCases, id: \.self) { Text($0.title).tag($0) }
        }
    }
}

private extension View {
    func footnoteStyle() -> some View {
        font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GeneralTab: View {
    @ObservedObject var model: AppModel
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section {
                Toggle(L("Fiske is on", "Fiske açık"), isOn: $model.settings.enabled)
                Toggle(L("Open at login", "Oturum açılınca başlat"),
                       isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            }
            Section(L("Battery", "Pil")) {
                Toggle(L("Show percentage in the menu bar", "Yüzdeyi menü çubuğunda göster"),
                       isOn: $model.settings.showBatteryInMenuBar)
                Toggle(L("Warn me when it is low", "Azalınca uyar"), isOn: $model.settings.batteryAlert)
                if model.settings.batteryAlert {
                    Picker(L("Warn at", "Uyarı seviyesi"), selection: $model.settings.batteryAlertLevel) {
                        ForEach([10, 15, 20, 30], id: \.self) { Text(L("\($0)%", "%\($0)")).tag($0) }
                    }
                }
            }
            Section {
                LabeledContent(L("Version", "Sürüm"),
                               value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")
                Button(L("Reset all settings…", "Tüm ayarları sıfırla…")) { confirmReset = true }
                    .confirmationDialog(L("Reset all settings?", "Tüm ayarlar sıfırlansın mı?"), isPresented: $confirmReset) {
                        Button(L("Reset", "Sıfırla"), role: .destructive) { model.resetSettings() }
                    } message: {
                        Text(L("Gestures, app settings and scrolling go back to their defaults.",
                               "Hareketler, uygulama ayarları ve kaydırma varsayılana döner."))
                    }
            }
        }
        .formStyle(.grouped)
    }
}
