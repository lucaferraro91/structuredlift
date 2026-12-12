// Apple Watch + Health auf dem iPhone: startet die Watch-App mit einem Krafttraining, empfängt die
// gespiegelte HKWorkoutSession und tauscht darüber Nachrichten aus: die Watch schickt Puls und Energie,
// das iPhone Übung, Pause und «Als Nächstes».
// Gespeichert wird das Workout auf der Watch (dort laufen die Sensoren); ohne Watch passiert hier nichts.
@preconcurrency import HealthKit
import Foundation
import Observation
import StructuredliftCore

@MainActor @Observable
final class HealthBridge {
    /// Aktueller Puls (Schläge/min), nil = keine Daten (keine Watch, Training nicht gestartet).
    private(set) var heartRate: Int?
    private(set) var activeKcal: Double = 0
    /// Die Watch zeichnet gerade auf (gespiegelte Session läuft).
    private(set) var watchConnected = false
    private(set) var lastError: String?

    /// Einstellung: beim Trainingsstart die Watch mitstarten.
    var useWatch: Bool {
        didSet { UserDefaults.standard.set(useWatch, forKey: "useWatch") }
    }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var delegate: Delegate?
    private var pending: WatchMessage?

    init() {
        useWatch = UserDefaults.standard.object(forKey: "useWatch") as? Bool ?? true
        guard HKHealthStore.isHealthDataAvailable() else { return }
        // Startet die Watch eine Session, wird sie hierher gespiegelt (auch wenn die App erst dafür geweckt wird).
        let d = Delegate(owner: self)
        delegate = d
        store.workoutSessionMirroringStartHandler = { s in
            Task { @MainActor in d.owner?.attach(s) }
        }
    }

    static let shareTypes: Set<HKSampleType> = [HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate), .workoutType()]
    static let readTypes: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), .workoutType()]

    /// Erlaubnis für Apple Health (iOS fragt nur beim ersten Mal).
    func authorize() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    /// Training gestartet: Watch-App mit einem Krafttraining öffnen.
    func startWorkout(_ state: WatchState) {
        guard useWatch, isAvailable else { return }
        pending = .state(state)
        Task {
            guard await authorize() else { return }
            let c = HKWorkoutConfiguration()
            c.activityType = .traditionalStrengthTraining
            c.locationType = .indoor
            do { try await store.startWatchApp(toHandle: c) } catch { lastError = error.localizedDescription }
        }
    }

    /// Neuen Stand an die Watch (Übung, Pause, Als Nächstes).
    func send(_ state: WatchState) { send(.state(state)) }

    /// Training beendet: Watch speichert das Workout in Apple Health.
    func finish() { send(.finish); reset() }
    /// Training verworfen: Watch beendet, ohne zu speichern.
    func discard() { send(.discard); reset() }

    private func send(_ m: WatchMessage) {
        guard let session else { pending = m; return }
        let data = m.encoded()
        Task { try? await session.sendToRemoteWorkoutSession(data: data) }
    }

    private func reset() {
        pending = nil
        heartRate = nil
        activeKcal = 0
    }

    fileprivate func attach(_ s: HKWorkoutSession) {
        session = s
        s.delegate = delegate
        watchConnected = true
        if let p = pending { pending = nil; send(p) }
    }

    fileprivate func ended() {
        session = nil
        watchConnected = false
        heartRate = nil
    }

    fileprivate func received(_ data: [Data]) {
        for d in data {
            if case .vitals(let hr, let kcal)? = WatchMessage.decode(d) {
                heartRate = hr
                activeKcal = kcal
            }
        }
    }

    /// HealthKit ruft die Delegates auf eigenen Threads auf; hier geht es zurück auf den Main Actor.
    private final class Delegate: NSObject, HKWorkoutSessionDelegate, @unchecked Sendable {
        weak var owner: HealthBridge?
        init(owner: HealthBridge) { self.owner = owner }

        func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {
            if to == .ended || to == .stopped { Task { @MainActor in self.owner?.ended() } }
        }
        func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) {
            let text = error.localizedDescription
            Task { @MainActor in self.owner?.lastError = text }
        }
        func workoutSession(_ s: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
            Task { @MainActor in self.owner?.ended() }
        }
        func workoutSession(_ s: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
            Task { @MainActor in self.owner?.received(data) }
        }
    }
}
