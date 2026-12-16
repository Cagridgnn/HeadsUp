import Foundation
import Testing
@testable import HeadsUp

// Sabit, boşaltılan bir ayar alanı: gerçek ayarlar etkilenmez. Alan paylaşıldığı için testler sırayla koşar.
@MainActor @Suite(.serialized)
struct PostureMonitorTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: "HeadsUpTests.Monitor")!
        defaults.removePersistentDomain(forName: "HeadsUpTests.Monitor")
    }

    /// Tabanı 0° olan, bağlı bir monitör.
    func makeMonitor() -> PostureMonitor {
        let m = PostureMonitor(defaults: defaults)
        m.setConnected(true)
        m.record(pitch: 0, at: t0)
        m.calibrate()
        return m
    }

    /// `from`..`to` arasında saniyede bir örnek.
    func feed(_ m: PostureMonitor, pitch: Double, from: Int, to: Int) {
        for s in from...to { m.record(pitch: pitch, at: t0 + TimeInterval(s)) }
    }

    @Test func smallDipIsNotSlouching() {
        let m = makeMonitor()
        m.record(pitch: -5, at: t0 + 1)
        #expect(!m.isSlouching)
    }

    @Test func alertsOnceAfter20sOfSlouching() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        feed(m, pitch: -20, from: 1, to: 20)
        #expect(alerts == 0)
        feed(m, pitch: -20, from: 21, to: 90)
        #expect(alerts == 1)
    }

    @Test func sittingUpResetsTheAlertTimer() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        feed(m, pitch: -20, from: 1, to: 15)
        feed(m, pitch: 0, from: 16, to: 21)           // 5 s dik
        feed(m, pitch: -20, from: 22, to: 40)
        #expect(alerts == 0)
        feed(m, pitch: -20, from: 41, to: 45)
        #expect(alerts == 1)
    }

    @Test func briefFlickerAtTheLimitDoesNotResetTheTimer() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        for s in 1...35 { m.record(pitch: s % 4 == 0 ? -9 : -11, at: t0 + TimeInterval(s)) }
        #expect(alerts == 1)
    }

    @Test func slouchTimeIsLoggedAndGapsAreSkipped() {
        let m = makeMonitor()
        feed(m, pitch: -20, from: 1, to: 61)          // 60 s kambur
        m.record(pitch: -20, at: t0 + 600)            // uzun boşluk sayılmaz
        #expect(m.slouchMinutes(on: t0) == 1)
        #expect(PostureMonitor(defaults: defaults).slouchMinutes(on: t0) == 1)
    }

    @Test func disconnectPausesTracking() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        feed(m, pitch: -20, from: 1, to: 15)
        m.setConnected(false)
        #expect(m.pitch == nil && !m.isSlouching)
        m.setConnected(true)
        feed(m, pitch: -20, from: 40, to: 55)
        #expect(alerts == 0)
    }

    @Test func noAlertOrLogWhileAwayFromTheMac() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        for s in 1...60 { m.record(pitch: -20, at: t0 + TimeInterval(s), idle: TimeInterval(s)) }  // kalktı
        #expect(alerts == 0)
        #expect(m.slouchMinutes(on: t0) == 0)
        m.record(pitch: -20, at: t0 + 61, idle: 0)    // döndü, hâlâ kambur
        #expect(alerts == 1)
    }

    @Test func readingWithoutInputStillAlerts() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        m.record(pitch: -20, at: t0 + 1, idle: 0)     // kamburken bir kez kaydırdı
        for s in 2...25 { m.record(pitch: -20, at: t0 + TimeInterval(s), idle: TimeInterval(s - 1)) }  // 24 s okuyor
        #expect(alerts == 1)
    }

    @Test func comingBackUprightDoesNotAlert() {
        let m = makeMonitor()
        var alerts = 0
        m.onAlert = { alerts += 1 }
        for s in 1...60 { m.record(pitch: -20, at: t0 + TimeInterval(s), idle: TimeInterval(s)) }
        feed(m, pitch: 0, from: 61, to: 70)           // dik oturup çalışıyor
        #expect(alerts == 0)
    }

    @Test func slouchTimeIsAlsoLoggedPerHour() {
        let m = makeMonitor()
        feed(m, pitch: -20, from: 1, to: 121)         // 2 dk kambur
        let hours = m.hourlyMinutes(on: t0)
        #expect(hours.count == 24)
        #expect(hours.reduce(0) { $0 + $1.minutes } == 2)
        #expect(hours.first { Calendar.current.isDate($0.hour, equalTo: t0, toGranularity: .hour) }?.minutes == 2)
        #expect(PostureMonitor(defaults: defaults).hourlyMinutes(on: t0).reduce(0) { $0 + $1.minutes } == 2)
    }

    @Test func baselinePersists() {
        let m = makeMonitor()
        m.record(pitch: 5, at: t0 + 1)
        m.calibrate()
        #expect(PostureMonitor(defaults: defaults).baseline == 5)
    }

    @Test func recentDaysEndsToday() {
        let days = makeMonitor().recentDays(7, endingAt: t0)
        #expect(days.count == 7)
        #expect(Calendar.current.isDate(days.last!.date, inSameDayAs: t0))
    }
}
