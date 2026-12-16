import Charts
import ServiceManagement
import SwiftUI

struct PostureView: View {
    @Bindable var monitor: PostureMonitor
    @State private var notificationsDenied = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @Environment(\.openWindow) private var openWindow

    private enum Status { case paused, uncalibrated, upright, slouching }

    private var status: Status {
        if monitor.pitch == nil { return .paused }
        if monitor.baseline == nil { return .uncalibrated }
        return monitor.isSlouching ? .slouching : .upright
    }

    /// Menü çubuğu ikonuyla aynı renkler.
    private var tint: Color {
        switch status {
        case .paused, .uncalibrated: .secondary
        case .upright: .green
        case .slouching: .orange
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            hero
            if notificationsDenied { notificationsWarning }
            calibrateButton
            sensitivity
            stats
            loginToggle
            Divider()
            HStack {
                // Menü çubuğu uygulamasında pencere arkada açılabiliyor; önce öne al.
                Button {
                    NSApp.activate()
                    openWindow(id: "stats")
                } label: { Label("İstatistikler", systemImage: "chart.bar.xaxis") }
                Spacer()
                Button { NSApplication.shared.terminate(nil) } label: { Label("Çıkış", systemImage: "power") }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .font(.callout)
        }
        .padding(16)
        .frame(width: 260)
        // Panel her açıldığında yeniden bakılır; kullanıcı Ayarlar'dan açıp dönebilir.
        .task {
            notificationsDenied = await Notifier.isDenied()
            launchAtLogin = SMAppService.mainApp.status == .enabled  // Ayarlar'dan kapatılmış olabilir
        }
    }

    private var notificationsWarning: some View {
        HStack {
            Label("Bildirimler kapalı", systemImage: "bell.slash.fill")
                .foregroundStyle(.orange)
            Spacer()
            Button("Ayarları aç") { Notifier.openSettings() }
                .controlSize(.small)
        }
        .font(.caption.weight(.medium))
        .padding(8)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .help("Kambur uyarısı bildirimle gelir; izin kapalıyken görünmez.")
    }

    private var hero: some View {
        let (symbol, title, detail): (String, String, String) = switch status {
        case .paused: ("airpods", String(localized: "Duraklatıldı"), String(localized: "AirPods'u tak, takip kendiliğinden başlar."))
        case .uncalibrated: ("figure.stand", String(localized: "Kalibre et"), String(localized: "Dik otur ve aşağıdaki butona bas."))
        case .upright: ("figure.stand", String(localized: "Dik"), offsetText)
        case .slouching: ("figure.stand", String(localized: "Kambur"), offsetText)
        }
        return VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(status == .paused || status == .uncalibrated ? Color.secondary : .white)
                .frame(width: 76, height: 76)
                .background(
                    status == .paused || status == .uncalibrated ? Color.primary.opacity(0.08) : tint,
                    in: Circle()
                )
                .contentTransition(.symbolEffect(.replace))
            Text(title).font(.title3.weight(.semibold))
            Text(detail)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary.opacity(0.75))
                .multilineTextAlignment(.center)
                .monospacedDigit()
        }
        .animation(.easeOut(duration: 0.2), value: status)
        .accessibilityElement(children: .combine)
    }

    /// Tabana göre baş açısı; eşik de gösterilir ki neden uyarı geldiği anlaşılsın.
    private var offsetText: String {
        guard let pitch = monitor.pitch, let baseline = monitor.baseline else { return "" }
        let drop = Int((baseline - pitch).rounded())
        let where_ = drop > 0 ? String(localized: "\(drop)° aşağıda")
            : drop < 0 ? String(localized: "\(-drop)° yukarıda") : String(localized: "tam hizada")
        return String(localized: "Başın \(where_) · sınır \(Int(monitor.threshold))°")
    }

    private var calibrateButton: some View {
        Button { monitor.calibrate() } label: {
            Label("Bu doğru duruşum", systemImage: "scope")
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .buttonStyle(.borderedProminent)
        .tint(status == .uncalibrated ? .accentColor : .secondary)
        .disabled(monitor.pitch == nil)
        .help("Dik otururken bas; bu açı taban olur.")
    }

    /// Kambur sayılmak için tabanın kaç derece altına inmek gerek. Küçük = daha hassas.
    private var sensitivity: some View {
        VStack(spacing: 2) {
            HStack {
                Text("Uyarı sınırı")
                Spacer()
                Text("\(Int(monitor.threshold))°").monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.primary.opacity(0.75))
            Slider(value: $monitor.threshold, in: 4...25, step: 1)
                .controlSize(.small)
                .accessibilityLabel("Uyarı sınırı, derece")
        }
    }

    private var loginToggle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Mac açılınca başlat", isOn: $launchAtLogin)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.caption)
                .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            if let loginError {
                Text(loginError).font(.caption2).foregroundStyle(.red)
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        guard enabled != (service.status == .enabled) else { return }
        do {
            if enabled { try service.register() } else { try service.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            launchAtLogin = service.status == .enabled
        }
    }

    private var stats: some View {
        let now = Date.now
        let days = monitor.recentDays(7, endingAt: now)
        let top = 30.0  // çubuk 30 dakikada dolar; fazlası taşmaz
        return VStack(spacing: 6) {
            Chart(days, id: \.date) { day in
                // Silik zemin: kambur olmayan günlerde de grafik boş görünmesin.
                BarMark(x: .value("Gün", day.date, unit: .day), yStart: .value("Zemin", 0), yEnd: .value("Zemin", top))
                    .foregroundStyle(Color.primary.opacity(0.08))
                    .cornerRadius(3)
                BarMark(x: .value("Gün", day.date, unit: .day), yStart: .value("Dakika", 0), yEnd: .value("Dakika", min(day.minutes, top)))
                    .foregroundStyle(Calendar.current.isDate(day.date, inSameDayAs: now) ? .orange : .orange.opacity(0.4))
                    .cornerRadius(3)
            }
            .chartYScale(domain: 0...top)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) {
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                }
            }
            .frame(height: 64)
            .accessibilityLabel("Son 7 günün kambur dakikaları")
            Label("Bugün \(Int(monitor.slouchMinutes(on: now))) dakika kambur", systemImage: "figure.fall")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
