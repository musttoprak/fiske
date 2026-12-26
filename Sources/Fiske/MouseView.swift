import FiskeCore
import SwiftUI

extension Color {
    static let fiske = Color(red: 0.93, green: 0.31, blue: 0.22)
}

/// The mouse seen from above, with a dot under every finger.
struct MouseSurface: View {
    /// Real surface size of a Magic Mouse in millimetres.
    static let size = CGSize(width: 51.5, height: 90.6)
    let contacts: [Contact]

    var body: some View {
        GeometryReader { box in
            let scale = box.size.width / Self.size.width
            ZStack {
                RoundedRectangle(cornerRadius: box.size.width * 0.46, style: .circular)
                    .fill(LinearGradient(colors: [Color(white: 1), Color(white: 0.91)], startPoint: .top, endPoint: .bottom))
                    .overlay {
                        RoundedRectangle(cornerRadius: box.size.width * 0.46, style: .circular)
                            .strokeBorder(Color(white: 0.78), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
                ForEach(contacts) { contact in
                    Circle()
                        .fill(Color.fiske)
                        .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 2))
                        .frame(width: 11 * scale, height: 11 * scale)
                        .position(x: contact.x * scale, y: (Self.size.height - contact.y) * scale)
                }
            }
        }
        .aspectRatio(Self.size.width / Self.size.height, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("\(contacts.count) fingers on the mouse", "Farede \(contacts.count) parmak"))
    }
}

/// A tiny diagram of one gesture: dots for fingers, ring for a click, arrow for a swipe.
struct GestureGlyph: View {
    let gesture: MouseGesture

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(.background.secondary)
                .strokeBorder(.tertiary, lineWidth: 1)
            VStack(spacing: 4) {
                if gesture == .threeFingerSwipeUp { arrow("arrow.up") }
                HStack(spacing: 1.5) {
                    if gesture == .threeFingerSwipeLeft { arrow("arrow.left") }
                    ForEach(0..<gesture.fingers, id: \.self) { _ in
                        Circle()
                            .fill(gesture.isClick ? .clear : Color.fiske)
                            .strokeBorder(Color.fiske, lineWidth: 1.5)
                            .frame(width: 4.5, height: 4.5)
                    }
                    if gesture == .threeFingerSwipeRight { arrow("arrow.right") }
                }
                if gesture == .threeFingerSwipeDown { arrow("arrow.down") }
            }
        }
        .frame(width: 32, height: 42)
        .accessibilityHidden(true)
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 6, weight: .bold)).foregroundStyle(Color.fiske)
    }
}
