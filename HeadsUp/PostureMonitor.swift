import Foundation
import Observation

/// Duruş durum makinesi. AirPods'tan gelen pitch (derece) ile kalibre edilmiş taban değeri karşılaştırır.
/// `now` parametreleri testte zamanı sürmek için.
@MainActor @Observable
final class PostureMonitor {
    private enum Key {
        static let baseline = "baselinePitch", threshold = "thresholdDegrees", log = "slouchLog"
        static let hourLog = "slouchHourLog"
    }

    /// Bu kadar süre kesintisiz kambur kalınca uyarı.
    static let alertDelay: TimeInterval = 20
    /// Örnekler arası bundan uzun boşluk sayılmaz (AirPods çıkarıldı, Mac uyudu).
    static let maxGap: TimeInterval = 3
    /// Sınır çevresindeki titreme sayacı sıfırlamasın: ancak bu kadar dik kalınca sıfırlanır.
    static let uprightGrace: TimeInterval = 5
    /// Klavye/fare bundan uzun süredir boştaysa kullanıcı Mac başında sayılmaz (okurken de pay kalsın).
    static let awayAfterIdle: TimeInterval = 60

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored var onAlert: () -> Void = {}

    /// "Bu doğru duruşum" anındaki pitch. nil = henüz kalibre edilmedi.
    var baseline: Double? { didSet { defaults.set(baseline, forKey: Key.baseline) } }
    /// Tabanın kaç derece altı kambur sayılır.
    var threshold: Double { didSet { defaults.set(threshold, forKey: Key.threshold) } }
    /// "yyyy-MM-dd" → o gün kambur geçen saniye.
    private(set) var slouchLog: [String: TimeInterval] { didSet { defaults.set(slouchLog, forKey: Key.log) } }
    /// "yyyy-MM-dd HH" → o saatte kambur geçen saniye. Saatlik kayıt 0.2'de başladı; öncesinin saatleri yok.
    /// shortcut: günde 24 anahtar, yıllar boyu UserDefaults'ta tutulur; çok büyürse eski saatleri budamak gerekir.
    private(set) var slouchHourLog: [String: TimeInterval] { didSet { defaults.set(slouchHourLog, forKey: Key.hourLog) } }

    private(set) var pitch: Double?          // nil = veri yok (AirPods takılı değil)
    private(set) var isConnected = false
    private var lastSample: Date?
    private var slouchStart: Date?
    private var uprightSince: Date?
    private var alerted = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        baseline = defaults.object(forKey: Key.baseline) as? Double
        threshold = defaults.object(forKey: Key.threshold) as? Double ?? 10
        slouchLog = defaults.dictionary(forKey: Key.log) as? [String: TimeInterval] ?? [:]
        slouchHourLog = defaults.dictionary(forKey: Key.hourLog) as? [String: TimeInterval] ?? [:]
    }

    var isSlouching: Bool {
        guard let baseline, let pitch else { return false }
        return baseline - pitch > threshold
    }

    func calibrate() { if let pitch { baseline = pitch } }

    /// `idle`: son klavye/fare hareketinden bu yana geçen süre.
    func record(pitch newPitch: Double, at now: Date = .now, idle: TimeInterval = 0) {
        // Kamburluk başladıktan sonra Mac'e dokunulmadıysa büyük ihtimalle ayağa kalktı:
        // son tuş masada, eğilme ayakta. Bu durumda ne uyarılır ne sayılır.
        let lastInput = now.addingTimeInterval(-idle)
        func usedMac(since start: Date?) -> Bool {
            guard let start, idle < Self.awayAfterIdle else { return false }
            return lastInput >= start
        }
        // Önceki örnekten bu yana geçen süre, önceki duruma aittir.
        if isSlouching, usedMac(since: slouchStart), let lastSample {
            let gap = now.timeIntervalSince(lastSample)
            if gap > 0, gap <= Self.maxGap {
                slouchLog[Self.dayKey(now), default: 0] += gap
                slouchHourLog[Self.hourKey(now), default: 0] += gap
            }
        }
        pitch = newPitch
        lastSample = now
        guard isSlouching else {
            let since = uprightSince ?? now
            uprightSince = since
            if now.timeIntervalSince(since) >= Self.uprightGrace { slouchStart = nil; alerted = false }
            return
        }
        uprightSince = nil
        let start = slouchStart ?? now
        slouchStart = start
        // Süre dolduysa ama ayaktaysa bekle; Mac'e kambur dönüp dokunduğu an uyar.
        if !alerted, usedMac(since: start), now.timeIntervalSince(start) >= Self.alertDelay {
            alerted = true
            onAlert()
        }
    }

    func setConnected(_ connected: Bool) {
        isConnected = connected
        guard !connected else { return }
        pitch = nil
        lastSample = nil
        slouchStart = nil
        uprightSince = nil
        alerted = false
    }

    func slouchMinutes(on date: Date) -> Double {
        (slouchLog[Self.dayKey(date)] ?? 0) / 60
    }

    func recentDays(_ count: Int, endingAt date: Date) -> [(date: Date, minutes: Double)] {
        let today = Calendar.current.startOfDay(for: date)
        return (0..<count).reversed().map { offset in
            let day = Calendar.current.date(byAdding: .day, value: -offset, to: today)!
            return (day, slouchMinutes(on: day))
        }
    }

    /// Verilen günün 24 saati, her biri o saatin başlangıcı ve kambur dakikası.
    func hourlyMinutes(on date: Date) -> [(hour: Date, minutes: Double)] {
        let start = Calendar.current.startOfDay(for: date)
        return (0..<24).map { h in
            let hour = Calendar.current.date(byAdding: .hour, value: h, to: start)!
            return (hour, (slouchHourLog[Self.hourKey(hour)] ?? 0) / 60)
        }
    }

    private static let hourFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH"
        return f
    }()

    static func hourKey(_ date: Date) -> String { hourFormatter.string(from: date) }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func dayKey(_ date: Date) -> String { formatter.string(from: date) }
}
