import AppKit
import FiskeCore
import SwiftUI
import UniformTypeIdentifiers

/// The menu that assigns an action. Actions needing detail ask for it before they are saved.
struct ActionPicker: View {
    let title: String
    let action: Action
    /// Non-nil inside an app profile, where "use the default" is also a choice.
    var inherit: (() -> Void)?
    var isInherited = false
    let onChange: (Action) -> Void

    private enum Detail: Identifiable { case keystroke, shortcut; var id: Self { self } }
    @State private var detail: Detail?

    var body: some View {
        Menu {
            if let inherit {
                Button(L("Same as all apps", "Tüm uygulamalarla aynı"), action: inherit)
                Divider()
            }
            Button(ActionKind.none.title) { onChange(.none) }
            ForEach(ActionKind.menuGroups, id: \.self) { group in
                Divider()
                ForEach(group, id: \.self) { kind in
                    Button(kind.title) { choose(kind) }
                }
            }
        } label: {
            Text(action.title).foregroundStyle(isInherited || action.kind == .none ? .secondary : .primary)
        }
        .fixedSize()
        .accessibilityLabel(title)
        .accessibilityValue(action.title)
        .popover(item: $detail, arrowEdge: .bottom) { item in
            switch item {
            case .keystroke:
                KeystrokeRecorder { onChange(Action(.keystroke, keystroke: $0)); detail = nil }
            case .shortcut:
                ShortcutList { onChange(Action(.runShortcut, target: $0)); detail = nil }
            }
        }
    }

    private func choose(_ kind: ActionKind) {
        switch kind {
        case .keystroke: detail = .keystroke
        case .runShortcut: detail = .shortcut
        case .openApp: if let url = chooseApplication() { onChange(Action(.openApp, target: url.path)) }
        default: onChange(Action(kind))
        }
    }
}

@MainActor
func chooseApplication() -> URL? {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.allowedContentTypes = [.applicationBundle]
    panel.prompt = L("Choose", "Seç")
    return panel.runModal() == .OK ? panel.url : nil
}

private struct KeystrokeRecorder: View {
    let onRecord: (Keystroke) -> Void
    @State private var monitor: Any?

    var body: some View {
        VStack(spacing: 6) {
            Text(L("Press the shortcut", "Kısayola bas")).font(.headline)
            Text(L("Include ⌘, ⌥ or ⌃, or use a function key.", "⌘, ⌥ veya ⌃ ile birlikte ya da bir F tuşu."))
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .onAppear {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if let key = Keyboard.keystroke(from: event) { onRecord(key); return nil }
                return event.keyCode == 53 ? event : nil // Esc closes the popover.
            }
        }
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}

private struct ShortcutList: View {
    let onPick: (String) -> Void
    @State private var names: [String]?

    var body: some View {
        Group {
            if let names, !names.isEmpty {
                List(names, id: \.self) { name in
                    Button(name) { onPick(name) }.buttonStyle(.plain)
                }
            } else {
                Text(names == nil ? L("Loading…", "Yükleniyor…")
                    : L("Create a shortcut in the Shortcuts app first.", "Önce Kestirmeler uygulamasında bir kestirme oluştur."))
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .frame(width: 260, height: 240)
        .task { names = await Self.load() }
    }

    private static func load() async -> [String] {
        await Task.detached {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["list"]
            process.standardOutput = pipe
            guard (try? process.run()) != nil else { return [] }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init).sorted()
        }.value
    }
}
