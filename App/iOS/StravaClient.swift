// Strava: Verbindung (Token im Schlüsselbund), Token erneuern, Training hochladen.
// Der Code-Tausch läuft über structuredride.com/api/strava/token (dort liegt das Client-Secret), der Upload
// direkt an Strava. Strava kann keine Sätze speichern – die stehen in der Beschreibung.
import Foundation
import Observation
import Security
import StructuredliftCore

@MainActor @Observable
final class StravaClient {
    /// Wörter im Strava-Text in der Sprache der App.
    static var words: StravaActivity.Words { .init(sets: L("Sätze"), volume: L("Volumen"), activity: L("Krafttraining")) }
    private(set) var token: StravaToken?
    private(set) var busy = false
    /// Hochgeladene Trainings: Training-ID → Strava-Aktivität.
    private(set) var uploaded: [UUID: Int] = [:]
    /// Letzter Fehler je Training (für die Anzeige im Training).
    var errors: [UUID: String] = [:]
    /// Trainings, für die gerade auf den Puls von der Watch gewartet wird.
    var preparing: Set<UUID> = []
    /// Nach «Training speichern» automatisch hochladen.
    var autoUpload: Bool {
        didSet { UserDefaults.standard.set(autoUpload, forKey: "stravaAuto") }
    }

    var isConnected: Bool { token != nil }

    enum Failure: LocalizedError {
        case notConnected, server(Int, String?), badResponse
        /// Strava hat die Datei verarbeitet und abgelehnt (nicht als Duplikat) – sicher, es anders nochmals zu versuchen.
        case fileRejected(String)
        var errorDescription: String? {
            switch self {
            case .notConnected: L("Nicht mit Strava verbunden.")
            case .server(let code, let msg): L("Strava antwortet mit Fehler \(code)") + (msg.map { ": \($0)" } ?? ".")
            case .badResponse: L("Unerwartete Antwort von Strava.")
            case .fileRejected(let msg): msg
            }
        }
    }

    init() {
        autoUpload = UserDefaults.standard.object(forKey: "stravaAuto") as? Bool ?? true
        token = Keychain.load().flatMap { try? JSONDecoder().decode(StravaToken.self, from: $0) }
        if let d = UserDefaults.standard.data(forKey: "stravaUploads"),
           let m = try? JSONDecoder().decode([UUID: Int].self, from: d) { uploaded = m }
    }

    // MARK: Verbinden

    /// Code aus der Strava-Anmeldung gegen ein Token tauschen.
    func connect(code: String) async throws {
        busy = true
        defer { busy = false }
        let t = try await exchange(["grant_type": "authorization_code", "code": code])
        save(t)
    }

    /// Verbindung trennen: Strava-Zugriff widerrufen (wenn möglich) und Token löschen.
    func disconnect() async {
        if let t = token {
            var r = URLRequest(url: StravaAuth.deauthorizeEndpoint)
            r.httpMethod = "POST"
            r.setValue("Bearer \(t.accessToken)", forHTTPHeaderField: "Authorization")
            _ = try? await URLSession.shared.data(for: r)
        }
        token = nil
        Keychain.delete()
    }

    // MARK: Hochladen

    /// Training hochladen; gibt die Strava-ID zurück. Zuerst als FIT-Datei mit echten Übungen (Strava zeigt sie
    /// im Trainingsprotokoll und in der Muskelkarte) und, falls vorhanden, dem Pulsverlauf. Lehnt Strava die Datei ab,
    /// wie bisher: mit Puls als TCX, sonst als manuelle Aktivität. Die Sätze stehen immer auch in der Beschreibung.
    @discardableResult
    func upload(_ w: Workout, log: TrainingLog, unit: WeightUnit,
                heartRate: [StravaFile.HeartRate] = [], kcal: Double? = nil) async throws -> Int {
        busy = true
        defer { busy = false }
        let id: Int
        do {
            id = try await uploadFile(w, log: log, unit: unit, heartRate: heartRate, kcal: kcal, fit: true)
        } catch Failure.fileRejected, Failure.server(400, _), Failure.server(422, _) {
            // Strava nimmt die FIT-Datei nicht an: wie bisher hochladen (TCX mit Puls bzw. manuell)
            id = heartRate.isEmpty ? try await uploadManual(w, log: log, unit: unit)
                                   : try await uploadFile(w, log: log, unit: unit, heartRate: heartRate, kcal: kcal, fit: false)
        }
        uploaded[w.id] = id
        if let d = try? JSONEncoder().encode(uploaded) { UserDefaults.standard.set(d, forKey: "stravaUploads") }
        return id
    }

    private func uploadManual(_ w: Workout, log: TrainingLog, unit: WeightUnit) async throws -> Int {
        let body = StravaActivity.formBody(StravaActivity.formFields(w, in: log, unit: unit, words: Self.words))
        var (status, data) = try await post(body: body, token: try await validToken())
        if status == 401 {   // abgelaufen oder widerrufen: einmal erneuern und nochmals
            let t = try await refresh(force: true)
            (status, data) = try await post(body: body, token: t)
        }
        guard (200..<300).contains(status) else { throw Failure.server(status, Self.message(data)) }
        guard let id = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["id"] as? Int else { throw Failure.badResponse }
        return id
    }

    /// Datei (FIT oder TCX) hochladen, warten bis Strava sie verarbeitet hat, dann Sportart auf Krafttraining setzen.
    private func uploadFile(_ w: Workout, log: TrainingLog, unit: WeightUnit,
                            heartRate: [StravaFile.HeartRate], kcal: Double?, fit: Bool) async throws -> Int {
        let file = fit ? StravaFit.fit(w, in: log, heartRate: heartRate, kcal: kcal) : StravaFile.tcx(w, heartRate: heartRate, kcal: kcal)
        let fields = fit ? StravaFit.uploadFields(w, in: log, unit: unit, words: Self.words)
                         : StravaFile.uploadFields(w, in: log, unit: unit, words: Self.words)
        let boundary = "structuredlift-\(UUID().uuidString)"
        let body = StravaFile.multipart(fields: fields, file: file, filename: fit ? "structuredlift.fit" : "structuredlift.tcx",
                                        boundary: boundary, contentType: fit ? "application/octet-stream" : "application/xml")
        func send(_ t: StravaToken) async throws -> (Int, Data) {
            var r = URLRequest(url: URL(string: "https://www.strava.com/api/v3/uploads")!)
            r.httpMethod = "POST"
            r.setValue("Bearer \(t.accessToken)", forHTTPHeaderField: "Authorization")
            r.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            r.httpBody = body
            let (data, resp) = try await URLSession.shared.data(for: r)
            return ((resp as? HTTPURLResponse)?.statusCode ?? 0, data)
        }
        var token = try await validToken()
        var (status, data) = try await send(token)
        if status == 401 { token = try await refresh(force: true); (status, data) = try await send(token) }
        guard (200..<300).contains(status) else { throw Failure.server(status, Self.message(data)) }
        guard var up = try? JSONDecoder().decode(StravaFile.UploadStatus.self, from: data) else { throw Failure.badResponse }

        // Strava verarbeitet die Datei im Hintergrund: bis ~40 s nachfragen
        var tries = 0
        while up.activityID == nil && up.error == nil && tries < 20 {
            try await Task.sleep(for: .seconds(2))
            var r = URLRequest(url: URL(string: "https://www.strava.com/api/v3/uploads/\(up.id)")!)
            r.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
            let (d, _) = try await URLSession.shared.data(for: r)
            if let s = try? JSONDecoder().decode(StravaFile.UploadStatus.self, from: d) { up = s }
            tries += 1
        }
        guard let activity = up.activityID ?? up.duplicateOf else {
            if let e = up.error { throw Failure.fileRejected(e) }
            throw Failure.server(0, L("Strava hat die Datei noch nicht verarbeitet – später nochmals versuchen."))
        }
        // Sportart (aus der Datei «Workout») auf Krafttraining setzen; Fehler hier sind nicht schlimm
        var r = URLRequest(url: URL(string: "https://www.strava.com/api/v3/activities/\(activity)")!)
        r.httpMethod = "PUT"
        r.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(StravaActivity.formBody([("sport_type", "WeightTraining")]).utf8)
        _ = try? await URLSession.shared.data(for: r)
        return activity
    }

    private func post(body: String, token: StravaToken) async throws -> (Int, Data) {
        var r = URLRequest(url: StravaAuth.uploadEndpoint)
        r.httpMethod = "POST"
        r.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(body.utf8)
        let (data, resp) = try await URLSession.shared.data(for: r)
        return ((resp as? HTTPURLResponse)?.statusCode ?? 0, data)
    }

    // MARK: Token

    private func validToken() async throws -> StravaToken {
        guard let t = token else { throw Failure.notConnected }
        return t.isExpired() ? try await refresh(force: true) : t
    }

    private func refresh(force: Bool) async throws -> StravaToken {
        guard let old = token else { throw Failure.notConnected }
        do {
            let t = try await exchange(["grant_type": "refresh_token", "refresh_token": old.refreshToken]).keepingName(of: old)
            save(t)
            return t
        } catch Failure.server(let code, let m) where code == 400 || code == 401 {
            // Zugriff in Strava widerrufen: Verbindung lokal ebenfalls lösen
            token = nil
            Keychain.delete()
            throw Failure.server(code, m ?? L("Bitte in den Einstellungen neu mit Strava verbinden."))
        }
    }

    private func exchange(_ fields: [String: String]) async throws -> StravaToken {
        var r = URLRequest(url: StravaAuth.tokenEndpoint)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(StravaActivity.formBody(fields.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }).utf8)
        let (data, resp) = try await URLSession.shared.data(for: r)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Failure.server(status, Self.message(data)) }
        guard let t = try? JSONDecoder().decode(StravaToken.self, from: data) else { throw Failure.badResponse }
        return t
    }

    private func save(_ t: StravaToken) {
        token = t
        if let d = try? JSONEncoder().encode(t) { Keychain.save(d) }
    }

    private static func message(_ data: Data) -> String? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (o["message"] as? String) ?? (o["error"] as? String)
    }

    /// Token nur auf diesem Gerät, erst nach dem ersten Entsperren lesbar, nicht in iCloud-Backups.
    private enum Keychain {
        static var query: [String: Any] { [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.structuredride.structuredlift.strava",
            kSecAttrAccount as String: "token",
        ] }
        static func save(_ d: Data) {
            SecItemDelete(query as CFDictionary)
            var q = query
            q[kSecValueData as String] = d
            q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(q as CFDictionary, nil)
        }
        static func load() -> Data? {
            var q = query
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: AnyObject?
            return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? out as? Data : nil
        }
        static func delete() { SecItemDelete(query as CFDictionary) }
    }
}
