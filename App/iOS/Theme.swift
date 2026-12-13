// Aussehen wie structuredride.com (src/site/site.css) und die Bike Sim Companion: immer dunkel, Gelb-Akzent, Barlow.
import SwiftUI
import UIKit

enum Theme {
    static let bg = Color(hex: 0x0e1820)
    static let panel = Color(hex: 0x15232e)
    static let panel2 = Color(hex: 0x1b2c39)
    static let text = Color(hex: 0xeef3f6)
    static let muted = Color(hex: 0xa0b2bf)
    static let line = Color.white.opacity(0.12)
    static let accent = Color(hex: 0xf5b700)
    static let accentText = Color(hex: 0x0e1820)

    enum Weight { case regular, medium, semibold }
    /// Fliesstext: Barlow, wächst mit Dynamic Type.
    static func text(_ style: Font.TextStyle = .body, _ weight: Weight = .regular) -> Font {
        let name = switch weight { case .regular: "Barlow-Regular"; case .medium: "Barlow-Medium"; case .semibold: "Barlow-SemiBold" }
        return .custom(name, size: size(style), relativeTo: style)
    }
    /// Überschriften, Titel und Beschriftungen: Barlow Condensed 600/700.
    static func heading(_ style: Font.TextStyle = .headline, bold: Bool = true) -> Font {
        .custom(bold ? "BarlowCondensed-Bold" : "BarlowCondensed-SemiBold", size: size(style), relativeTo: style)
    }
    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}

/// Liste/Formular im Website-Look: Hintergrund `bg`, Zeilen auf `panel`, Trennlinien `line`.
struct WebList<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        List {
            Group { content }
                .listRowBackground(Theme.panel)
                .listRowSeparatorTint(Theme.line)
        }
        .scrollContentBackground(.hidden)
        .background { Theme.bg.ignoresSafeArea() }   // auch hinter Tastatur und Leisten, sonst blitzt Schwarz durch
    }
}

/// Abschnitts-Überschrift wie die Beschriftungen der Website: Barlow Condensed, Grossbuchstaben, gesperrt.
struct Hdr: View {
    let text: Text
    init(_ key: LocalizedStringKey) { text = Text(key) }
    init(verbatim: String) { text = Text(verbatim) }
    var body: some View {
        text.textCase(.uppercase).font(Theme.heading(.footnote, bold: false)).tracking(1.4).foregroundStyle(Theme.muted)
    }
}

struct WebSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View { Section { content } header: { Hdr(title) } }
}

/// Navigationsleiste im Website-Look (durchsichtig – mit deckendem Hintergrund blendet iOS den grossen Titel aus).
@MainActor enum WebAppearance {
    static func apply() {
        func font(_ name: String, _ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
            UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .bold))
        }
        let text = UIColor(Theme.text)
        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.titleTextAttributes = [.font: font("BarlowCondensed-Bold", 19, .headline), .foregroundColor: text, .kern: 0.6]
        nav.largeTitleTextAttributes = [.font: font("BarlowCondensed-Bold", 34, .largeTitle), .foregroundColor: text, .kern: 0.6]
        let plain = [NSAttributedString.Key.font: font("Barlow-Medium", 17, .body)]
        nav.buttonAppearance.normal.titleTextAttributes = plain
        nav.backButtonAppearance.normal.titleTextAttributes = plain
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        // Tab-Leiste wie in der Companion: Barlow Condensed, gewählter Tab zusätzlich mit hellem Hintergrund (nicht nur Farbe)
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(Theme.bg)
        tab.shadowColor = UIColor(Theme.line)
        let tabFont = UIFont(name: "BarlowCondensed-SemiBold", size: 12) ?? .systemFont(ofSize: 12)
        for item in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            item.normal.titleTextAttributes = [.font: tabFont, .kern: 0.8, .foregroundColor: UIColor(Theme.muted)]
            item.normal.iconColor = UIColor(Theme.muted)
            item.selected.titleTextAttributes = [.font: tabFont, .kern: 0.8, .foregroundColor: UIColor(Theme.accent)]
            item.selected.iconColor = UIColor(Theme.accent)
        }
        tab.selectionIndicatorImage = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 44)).image { _ in
            UIColor(Theme.panel2).setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 2, width: 64, height: 40), cornerRadius: 10).fill()
            UIColor(Theme.accent).setFill()
            UIBezierPath(roundedRect: CGRect(x: 20, y: 0, width: 24, height: 3), cornerRadius: 1.5).fill()
        }.resizableImage(withCapInsets: UIEdgeInsets(top: 10, left: 22, bottom: 10, right: 22))
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        let seg = font("BarlowCondensed-SemiBold", 15, .subheadline)
        UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(Theme.accent)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: seg, .foregroundColor: text], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: seg, .foregroundColor: UIColor(Theme.accentText)], for: .selected)
    }
}

/// Über die App: Version und Lizenz der Schriften (SIL Open Font License verlangt den Lizenztext).
struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
    private var license: String {
        Bundle.main.url(forResource: "LICENSE", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            ?? L("Lizenztext nicht gefunden.")
    }
    var body: some View {
        WebList {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("STRUCTUREDLIFT").font(Theme.heading(.title2)).tracking(0.9)
                    Text("Version \(version)").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                }
            }
            WebSection("Schriften") {
                Text("Die App verwendet **Barlow** und **Barlow Condensed** – wie structuredride.com. Copyright 2017 The Barlow Project Authors. Lizenz: SIL Open Font License 1.1.")
                DisclosureGroup("Lizenztext anzeigen") {
                    Text(license).font(Theme.text(.caption)).foregroundStyle(Theme.muted).textSelection(.enabled)
                }
            }
        }
        .navigationTitle("Über die App")
        .navigationBarTitleDisplayMode(.inline)
    }
}
