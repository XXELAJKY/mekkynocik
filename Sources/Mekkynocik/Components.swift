import AppKit
import SwiftUI

extension Color {
    /// Background of grouped rows, in both appearances.
    static let card = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.10)
            : NSColor(white: 1, alpha: 0.85)
    })
}

/// A group of rows, like in System Settings.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Color.card, in: shape)
            .overlay(shape.strokeBorder(.primary.opacity(0.08)))
    }
}

struct CardRow<Content: View>: View {
    var divider = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            if divider { Divider().padding(.leading, 8) }
            HStack(spacing: 8) { content }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .frame(minHeight: 30)
        }
    }
}

struct IconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 13
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(minWidth: size + 11, minHeight: size + 11)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Name of the tab with an optional action on the right.
struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack {
            Text(title).font(.system(size: 12, weight: .semibold))
            Spacer()
            trailing
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 18)
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// "Delete all" with an inline confirmation, so that no dialog closes the panel.
struct ClearHeader: View {
    let title: String
    let visible: Bool
    let question: () -> String
    let action: () -> Void
    @State private var asking: String?

    var body: some View {
        VStack(spacing: 6) {
            SectionHeader(title: title) {
                if visible && asking == nil {
                    Button("Vymazať všetko") { asking = question() }
                        .buttonStyle(.link)
                        .font(.system(size: 12))
                }
            }
            if let asking {
                Card {
                    VStack(spacing: 6) {
                        Text(asking)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Button("Áno, vymazať", role: .destructive) { action(); self.asking = nil }
                            Button("Zrušiť") { self.asking = nil }
                        }
                    }
                    .font(.system(size: 12))
                    .padding(8)
                }
            }
        }
    }
}

/// As tall as its content, scrolling only above the limit.
struct FittingScroll<Content: View>: View {
    var maxHeight: CGFloat = 320
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .frame(height: min(max(height, 30), maxHeight))
    }
}

struct Message: View {
    let text: String

    var body: some View {
        Card {
            Text(text)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(14)
        }
    }
}
