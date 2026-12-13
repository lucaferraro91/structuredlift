// Krafttraining auf der Watch: HKWorkoutSession mit Puls und Energie, gespiegelt aufs iPhone.
// Das iPhone schickt Übung, Pause und «Als Nächstes»; am Ende speichert die Watch das Workout in Apple Health.
@preconcurrency import HealthKit
import Foundation
import Observation
import WatchKit
import StructuredliftCore

@MainActor @Observable
final class WatchWorkout {
    static let shared = WatchWorkout()

#if DEBUG
    /// Nur für Screenshots im Simulator: Start mit «-WatchDemo» zeigt ein laufendes Training mit Beispielwerten.
    func demoIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains("-WatchDemo") else { return }
        running = true; start = .now.addingTimeInterval(-1234); heartRate = 128; activeKcal = 212
        state = WatchState(title: "531 Deadlift", exercise: "D. Leg Raise", setsDone: 12, setsTotal: 14,
                           restEnd: .now.addingTimeInterval(95), next: "D. Leg Raise: 76 kg × 10")
    }
#endif

    private(set) var running = false
    private(set) var start: Date?
    private(set) var heartRate: Int?
    private(set) var activeKcal: Double = 0
    private(set) var state: WatchState?
    private(set) var saved: Date?
    /// Training beendet, Workout wird noch in Apple Health gespeichert.
    private(set) var saving = false
    private(set) var error: String?

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var delegate: Delegate?
    private var restAlarm: Task<Void, Never>?
    /// Vom iPhone verlangt: nicht speichern.
    private var discardRequested = false
    private var finishing = false

    func authorize() async -> Bool {
        let share: Set<HKSampleType> = [.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), .workoutType()]
        do { try await store.requestAuthorization(toShare: share, read: read); return true }
        catch { self.error = error.localizedDescription; return false }
    }

    /// Session starten (vom iPhone ausgelöst oder direkt auf der Watch).
    func begin(_ config: HKWorkoutConfiguration? = nil) async {
        guard session == nil else { return }
        guard await authorize() else { return }
        let c = config ?? {
            let c = HKWorkoutConfiguration()
            c.activityType = .traditionalStrengthTraining
            c.locationType = .indoor
            return c
        }()
        do {
            let s = try HKWorkoutSession(healthStore: store, configuration: c)
            let b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: c)
            let d = Delegate(owner: self)
            s.delegate = d
            b.delegate = d
            delegate = d
            session = s
            builder = b
            saved = nil
            error = nil
            let now = Date()
            s.startActivity(with: now)
            start = now
            running = true
            // Aufs iPhone spiegeln (dort erscheint der Puls) – parallel zum Start der Aufzeichnung
            Task { try? await s.startMirroringToCompanionDevice() }
            try await b.beginCollection(at: now)
        } catch {
            self.error = error.localizedDescription
            session = nil
            builder = nil
        }
    }

    /// Beenden und in Apple Health speichern.
    /// Die Ansicht geht sofort zurück (mit kurzem Tippen); gespeichert wird danach im Hintergrund.
    func finish() async {
        guard !finishing, let s = session, let b = builder else { return }
        finishing = true
        saving = true
        defer { finishing = false; saving = false }
        let end = Date()
        let title = state?.title
        clear()
        WKInterfaceDevice.current().play(.stop)
        if s.state != .ended { s.end() }
        do {
            try await b.endCollection(at: end)
            if let title {
                try? await b.addMetadata([HKMetadataKeyWorkoutBrandName: "Structuredlift", "Structuredlift.Plan": title])
            }
            _ = try await b.finishWorkout()
            saved = end
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Beenden ohne zu speichern.
    func discard() {
        guard let s = session else { return }
        let b = builder
        clear()
        WKInterfaceDevice.current().play(.stop)
        if s.state != .ended { s.end() }
        b?.discardWorkout()
    }

    /// Session wurde beendet, ohne dass die Watch selbst beendet hat (das iPhone hat die gespiegelte Session
    /// beendet): speichern oder – wenn das iPhone «Verwerfen» geschickt hat – verwerfen.
    fileprivate func sessionEnded() {
        guard session != nil, !finishing else { return }
        if discardRequested { discard() } else { Task { await finish() } }
    }

    private func clear() {
        discardRequested = false
        session = nil
        builder = nil
        running = false
        start = nil
        heartRate = nil
        activeKcal = 0
        state = nil
        restAlarm?.cancel()
    }

    fileprivate func received(_ data: [Data]) {
        for d in data {
            switch WatchMessage.decode(d) {
            case .state(let s)?:
                // Erste Nachricht vom iPhone = Verbindung steht: Puls gleich schicken statt auf den nächsten Messwert zu warten
                if state == nil { sendVitals() }
                apply(s)
            case .finish?: Task { await finish() }
            case .discard?: discardRequested = true; discard()
            case .vitals?, nil: break
            }
        }
    }

    private func apply(_ s: WatchState) {
        let restChanged = s.restEnd != state?.restEnd
        state = s
        guard restChanged else { return }
        restAlarm?.cancel()
        guard let end = s.restEnd, end > .now else { return }
        // Pause vorbei: kräftig vibrieren (das iPhone liegt oft weg).
        restAlarm = Task { @MainActor in
            try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow))
            guard !Task.isCancelled else { return }
            WKInterfaceDevice.current().play(.notification)
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { WKInterfaceDevice.current().play(.start) }
        }
    }

    fileprivate func collected(_ b: HKLiveWorkoutBuilder, _ types: Set<HKSampleType>) {
        if types.contains(HKQuantityType(.heartRate)),
           let q = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity() {
            heartRate = Int(q.doubleValue(for: .count().unitDivided(by: .minute())).rounded())
        }
        if types.contains(HKQuantityType(.activeEnergyBurned)),
           let q = b.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity() {
            activeKcal = q.doubleValue(for: .kilocalorie())
        }
        sendVitals()
    }

    /// Puls und Energie ans iPhone (gespiegelte Session).
    private func sendVitals() {
        guard let s = session, heartRate != nil || activeKcal > 0 else { return }
        let data = WatchMessage.vitals(heartRate: heartRate, kcal: activeKcal).encoded()
        Task { try? await s.sendToRemoteWorkoutSession(data: data) }
    }

    fileprivate func failed(_ text: String) { error = text }

    private final class Delegate: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate, @unchecked Sendable {
        weak var owner: WatchWorkout?
        init(owner: WatchWorkout) { self.owner = owner }

        func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {
            if to == .ended { Task { @MainActor in self.owner?.sessionEnded() } }
        }
        func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) {
            let t = error.localizedDescription
            Task { @MainActor in self.owner?.failed(t) }
        }
        func workoutSession(_ s: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
            Task { @MainActor in self.owner?.received(data) }
        }
        func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
            Task { @MainActor in self.owner?.collected(b, types) }
        }
        func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    }
}

/// Startet das iPhone ein Training (startWatchApp), weckt watchOS die App hier.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in await WatchWorkout.shared.begin(workoutConfiguration) }
    }
}
