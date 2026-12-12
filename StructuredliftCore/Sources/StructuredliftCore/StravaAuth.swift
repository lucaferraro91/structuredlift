// Strava-Anmeldung: Adresse für die Anmeldung, Auswertung der Rückleitung und das Token (liegt im Schlüsselbund).
import Foundation

public struct StravaToken: Codable, Sendable, Equatable {
    public var accessToken: String
    public var refreshToken: String
    /// Ablauf des Zugangstokens (Sekunden seit 1970, wie von Strava geliefert).
    public var expiresAt: TimeInterval
    public var athleteName: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token", refreshToken = "refresh_token", expiresAt = "expires_at", athleteName, athlete
    }
    private struct Athlete: Codable { var firstname: String?; var lastname: String? }

    public init(accessToken: String, refreshToken: String, expiresAt: TimeInterval, athleteName: String? = nil) {
        self.accessToken = accessToken; self.refreshToken = refreshToken; self.expiresAt = expiresAt; self.athleteName = athleteName
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accessToken = try c.decode(String.self, forKey: .accessToken)
        refreshToken = try c.decode(String.self, forKey: .refreshToken)
        expiresAt = try c.decode(TimeInterval.self, forKey: .expiresAt)
        if let n = try c.decodeIfPresent(String.self, forKey: .athleteName) {
            athleteName = n
        } else if let a = try c.decodeIfPresent(Athlete.self, forKey: .athlete) {
            let n = [a.firstname, a.lastname].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            athleteName = n.isEmpty ? nil : n
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(accessToken, forKey: .accessToken)
        try c.encode(refreshToken, forKey: .refreshToken)
        try c.encode(expiresAt, forKey: .expiresAt)
        try c.encodeIfPresent(athleteName, forKey: .athleteName)
    }

    /// Eine Minute Reserve, damit das Token nicht mitten im Upload abläuft.
    public func isExpired(at now: Date = .now) -> Bool { expiresAt <= now.timeIntervalSince1970 + 60 }

    /// Ein Refresh liefert evtl. kein Athletenobjekt – den Namen dann behalten.
    public func keepingName(of old: StravaToken?) -> StravaToken {
        var t = self
        if t.athleteName == nil { t.athleteName = old?.athleteName }
        return t
    }
}

public enum StravaAuth {
    public static let clientID = "296486"
    public static let callbackScheme = "structuredlift"
    /// Strava verlangt, dass der Host der Rückleitung der «Authorization Callback Domain» der API-App entspricht.
    public static let redirectURI = "structuredlift://structuredride.com/strava"
    public static let scope = "activity:write"
    public static let tokenEndpoint = URL(string: "https://structuredride.com/api/strava/token")!
    public static let uploadEndpoint = URL(string: "https://www.strava.com/api/v3/activities")!
    public static let deauthorizeEndpoint = URL(string: "https://www.strava.com/oauth/deauthorize")!

    public static func authorizeURL(state: String) -> URL {
        var c = URLComponents(string: "https://www.strava.com/oauth/mobile/authorize")!
        c.queryItems = [
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "approval_prompt", value: "auto"),
            .init(name: "scope", value: scope),
            .init(name: "state", value: state),
        ]
        return c.url!
    }

    public enum CallbackError: Error, Equatable { case denied, wrongState, missingScope, noCode }

    /// Rückleitung auswerten: Code zurückgeben, wenn alles stimmt.
    public static func code(from callback: URL, state: String) throws(CallbackError) -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func v(_ n: String) -> String? { items.first { $0.name == n }?.value }
        if v("error") != nil { throw .denied }
        guard v("state") == state else { throw .wrongState }
        let scopes = (v("scope") ?? "").split(separator: ",").map(String.init)
        guard scopes.contains("activity:write") else { throw .missingScope }
        guard let code = v("code"), !code.isEmpty else { throw .noCode }
        return code
    }

    public static func activityURL(_ id: Int) -> URL { URL(string: "https://www.strava.com/activities/\(id)")! }
}
