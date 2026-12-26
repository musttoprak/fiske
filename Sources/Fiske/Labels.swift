import FiskeCore

extension MouseGesture {
    var title: String {
        switch self {
        case .oneFingerTap: return L("One-finger tap", "Tek parmak dokunma")
        case .twoFingerTap: return L("Two-finger tap", "İki parmak dokunma")
        case .threeFingerTap: return L("Three-finger tap", "Üç parmak dokunma")
        case .twoFingerClick: return L("Two-finger click", "İki parmak tıklama")
        case .threeFingerClick: return L("Three-finger click", "Üç parmak tıklama")
        case .threeFingerSwipeLeft: return L("Swipe left", "Sola kaydırma")
        case .threeFingerSwipeRight: return L("Swipe right", "Sağa kaydırma")
        case .threeFingerSwipeUp: return L("Swipe up", "Yukarı kaydırma")
        case .threeFingerSwipeDown: return L("Swipe down", "Aşağı kaydırma")
        }
    }
}

extension ActionKind {
    /// Groups shown in the action menu, in order.
    static let menuGroups: [[ActionKind]] = [
        [.leftClick, .rightClick, .middleClick],
        [.missionControl, .appExpose, .showDesktop, .launcher],
        [.nextTab, .previousTab, .closeTab, .reopenTab, .back, .forward],
        [.playPause, .nextTrack, .previousTrack, .mute],
        [.screenshot, .lockScreen],
        [.keystroke, .openApp, .runShortcut],
    ]

    var title: String {
        switch self {
        case .none: return L("Do nothing", "Hiçbir şey yapma")
        case .leftClick: return L("Click", "Sol tık")
        case .rightClick: return L("Right click", "Sağ tık")
        case .middleClick: return L("Middle click", "Orta tık")
        case .missionControl: return "Mission Control"
        case .appExpose: return "App Exposé"
        case .showDesktop: return L("Show desktop", "Masaüstünü göster")
        case .launcher: return L("Apps", "Uygulamalar")
        case .nextTab: return L("Next tab", "Sonraki sekme")
        case .previousTab: return L("Previous tab", "Önceki sekme")
        case .closeTab: return L("Close tab", "Sekmeyi kapat")
        case .reopenTab: return L("Reopen closed tab", "Kapanan sekmeyi aç")
        case .back: return L("Back", "Geri")
        case .forward: return L("Forward", "İleri")
        case .playPause: return L("Play or pause", "Oynat veya duraklat")
        case .nextTrack: return L("Next track", "Sonraki parça")
        case .previousTrack: return L("Previous track", "Önceki parça")
        case .mute: return L("Mute", "Sesi kapat")
        case .screenshot: return L("Copy part of the screen", "Ekrandan seçip kopyala")
        case .lockScreen: return L("Lock screen", "Ekranı kilitle")
        case .keystroke: return L("Keyboard shortcut…", "Klavye kısayolu…")
        case .openApp: return L("Open app…", "Uygulama aç…")
        case .runShortcut: return L("Run a Shortcut…", "Kestirme çalıştır…")
        }
    }
}

extension Action {
    var title: String {
        switch kind {
        case .keystroke: return keystroke?.label ?? kind.title
        case .openApp:
            guard let target else { return kind.title }
            let name = String(target.split(separator: "/").last ?? "").replacingOccurrences(of: ".app", with: "")
            return L("Open \(name)", "\(name) aç")
        case .runShortcut: return target ?? kind.title
        default: return kind.title
        }
    }
}

extension ScrollMode {
    var title: String {
        switch self {
        case .normal: return L("Scroll normally", "Normal kaydır")
        case .volume: return L("Change volume", "Sesi ayarla")
        case .brightness: return L("Change brightness", "Parlaklığı ayarla")
        case .zoom: return L("Zoom in and out", "Yakınlaştır, uzaklaştır")
        case .tabs: return L("Switch tabs", "Sekme değiştir")
        }
    }
}
