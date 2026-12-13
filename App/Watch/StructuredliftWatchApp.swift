// Structuredlift – Apple-Watch-App: Puls, Dauer, Übung und Satzpause während des Krafttrainings.
import SwiftUI
import StructuredliftCore

enum WTheme {
    static let bg = Color(red: 0x0e / 255, green: 0x18 / 255, blue: 0x20 / 255)
    static let text = Color(red: 0xee / 255, green: 0xf3 / 255, blue: 0xf6 / 255)
    static let muted = Color(red: 0xa0 / 255, green: 0xb2 / 255, blue: 0xbf / 255)
    static let accent = Color(red: 0xf5 / 255, green: 0xb7 / 255, blue: 0)
}

@main
struct StructuredliftWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) var appDelegate
#if DEBUG
    init() { WatchWorkout.shared.demoIfRequested() }
#endif
    var body: some Scene {
        WindowGroup {
            WatchHome(w: WatchWorkout.shared)
                .foregroundStyle(WTheme.text)
                .tint(WTheme.accent)
                .background(WTheme.bg)
        }
    }
}

struct WatchHome: View {
    let w: WatchWorkout
    @State private var confirmEnd = false

    var body: some View {
        if w.running {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Image(systemName: "heart.fill").foregroundStyle(WTheme.accent).accessibilityHidden(true)
                            Text(w.heartRate.map(String.init) ?? "--").font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
                            Text("Puls").font(.footnote).foregroundStyle(WTheme.muted)
                        }
                        .accessibilityElement(children: .combine)
                        HStack {
                            Text(clock(ctx.date.timeIntervalSince(w.start ?? ctx.date))).monospacedDigit()
                            Spacer()
                            Text("\(Int(w.activeKcal)) kcal").foregroundStyle(WTheme.muted)
                        }
                        .font(.footnote)
                        if let s = w.state {
                            if let end = s.restEnd, end > ctx.date {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("PAUSE").font(.caption2).foregroundStyle(WTheme.muted)
                                    Text(clock(end.timeIntervalSince(ctx.date))).font(.system(size: 32, weight: .bold, design: .rounded)).monospacedDigit()
                                        .foregroundStyle(WTheme.accent)
                                }
                            }
                            if let next = s.next ?? s.exercise {
                                Text(next).font(.footnote.weight(.semibold)).lineLimit(3)
                            } else {
                                Label("Alle Sätze erledigt", systemImage: "checkmark.circle").font(.footnote)
                            }
                            Text("\(s.setsDone) / \(s.setsTotal) Sätze · \(s.title)").font(.caption2).foregroundStyle(WTheme.muted).lineLimit(2)
                        }
                        Button(role: .destructive) { confirmEnd = true } label: { Label("Beenden", systemImage: "stop.fill") }
                            .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)   // runde Ecken schneiden sonst den Rand ab (z. B. «12 / 14 Sätze» unten links)
                    .padding(.bottom, 12)
                }
            }
            .confirmationDialog("Training beenden?", isPresented: $confirmEnd) {
                Button("Speichern") { Task { await w.finish() } }
                Button("Verwerfen", role: .destructive) { w.discard() }
            }
        } else {
            ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "dumbbell.fill").font(.title2).foregroundStyle(WTheme.accent).accessibilityHidden(true)
                Text("Structuredlift").font(.headline)
                if w.saving {
                    HStack(spacing: 6) { ProgressView().frame(width: 18); Text("Wird in Health gespeichert …").font(.caption2) }
                } else if let saved = w.saved {
                    Label("In Health gespeichert · \(saved.formatted(date: .omitted, time: .shortened))", systemImage: "checkmark.circle")
                        .font(.footnote).multilineTextAlignment(.center)
                } else {
                    Text("Starte ein Training auf dem iPhone – die Watch öffnet sich dann von selbst und misst den Puls.")
                        .font(.footnote).foregroundStyle(WTheme.muted).multilineTextAlignment(.center)
                }
                Button("Ohne iPhone starten") { Task { await w.begin() } }
                if let e = w.error { Text(e).font(.caption2).foregroundStyle(WTheme.muted).multilineTextAlignment(.center) }
            }
            .frame(maxWidth: .infinity)
            }
        }
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded(.up)))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
