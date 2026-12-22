// Strava-Upload als Datei (mit Pulsverlauf): TCX ohne GPS, nur Zeit und Puls. Strava legt daraus eine
// Aktivität an (POST /api/v3/uploads, multipart); danach setzt die App die Sportart auf Krafttraining.
import Foundation

public enum StravaFile {
    /// Ein Pulswert (Schläge/min) zu einem Zeitpunkt.
    public struct HeartRate: Sendable, Equatable {
        public var date: Date
        public var bpm: Int
        public init(date: Date, bpm: Int) { self.date = date; self.bpm = bpm }
    }

    static func iso(_ d: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }

    static func xml(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// TCX mit einer Runde vom Start bis zum Ende; Pulswerte nur innerhalb des Trainings, sortiert.
    /// Am Anfang und Ende steht je ein Punkt, damit Strava die ganze Dauer übernimmt.
    public static func tcx(_ w: Workout, heartRate: [HeartRate], kcal: Double? = nil, notes: String? = nil) -> Data {
        let end = max(w.end, w.start.addingTimeInterval(60))
        let hr = heartRate.filter { $0.date >= w.start && $0.date <= end && $0.bpm > 0 }.sorted { $0.date < $1.date }
        var pts: [(Date, Int?)] = hr.map { ($0.date, $0.bpm) }
        if pts.first.map({ $0.0 > w.start }) ?? true { pts.insert((w.start, hr.first?.bpm), at: 0) }
        if pts.last.map({ $0.0 < end }) ?? true { pts.append((end, hr.last?.bpm)) }
        var s = """
        <?xml version="1.0" encoding="UTF-8"?>
        <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
         <Activities>
          <Activity Sport="Other">
           <Id>\(iso(w.start))</Id>
           <Lap StartTime="\(iso(w.start))">
            <TotalTimeSeconds>\(Int(end.timeIntervalSince(w.start).rounded()))</TotalTimeSeconds>
            <DistanceMeters>0</DistanceMeters>
            <Calories>\(Int((kcal ?? 0).rounded()))</Calories>

        """
        if !hr.isEmpty {
            let avg = Double(hr.reduce(0) { $0 + $1.bpm }) / Double(hr.count)
            s += "    <AverageHeartRateBpm><Value>\(Int(avg.rounded()))</Value></AverageHeartRateBpm>\n"
            s += "    <MaximumHeartRateBpm><Value>\(hr.map(\.bpm).max()!)</Value></MaximumHeartRateBpm>\n"
        }
        s += "    <Intensity>Active</Intensity>\n    <TriggerMethod>Manual</TriggerMethod>\n    <Track>\n"
        for (d, bpm) in pts {
            s += "     <Trackpoint><Time>\(iso(d))</Time>"
            if let bpm { s += "<HeartRateBpm><Value>\(bpm)</Value></HeartRateBpm>" }
            s += "</Trackpoint>\n"
        }
        s += "    </Track>\n   </Lap>\n"
        if let notes, !notes.isEmpty { s += "   <Notes>\(xml(notes))</Notes>\n" }
        s += "  </Activity>\n </Activities>\n</TrainingCenterDatabase>\n"
        return Data(s.utf8)
    }

    /// Formular für POST /api/v3/uploads (multipart/form-data) – Felder und die Datei.
    public static func multipart(fields: [(String, String)], file: Data, filename: String, boundary: String,
                                 contentType: String = "application/xml") -> Data {
        var d = Data()
        func add(_ s: String) { d.append(Data(s.utf8)) }
        for (k, v) in fields {
            add("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n")
        }
        add("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\nContent-Type: \(contentType)\r\n\r\n")
        d.append(file)
        add("\r\n--\(boundary)--\r\n")
        return d
    }

    /// Felder zum Upload: Name, Beschreibung mit den Sätzen, Dateityp, eigene ID.
    public static func uploadFields(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg,
                                    words: StravaActivity.Words = .init()) -> [(String, String)] {
        [("data_type", "tcx"),
         ("name", w.name.isEmpty ? words.activity : w.name),
         ("description", StravaActivity.description(w, in: log, unit: unit, words: words)),
         ("external_id", "structuredlift-\(w.id.uuidString.lowercased()).tcx")]
    }

    /// Stand eines Uploads (GET /api/v3/uploads/{id}).
    public struct UploadStatus: Decodable, Sendable, Equatable {
        public var id: Int
        public var status: String?
        public var error: String?
        public var activityID: Int?
        enum CodingKeys: String, CodingKey { case id, status, error, activityID = "activity_id" }

        /// Strava meldet doppelte Dateien als Fehler mit einem Link «… duplicate of /activities/123».
        public var duplicateOf: Int? {
            guard let e = error, e.localizedCaseInsensitiveContains("duplicate"),
                  let r = e.range(of: #"activities/(\d+)"#, options: .regularExpression) else { return nil }
            return Int(e[r].dropFirst("activities/".count))
        }
    }
}
