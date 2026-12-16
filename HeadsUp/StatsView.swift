import Charts
import SwiftUI

/// Ayrıntılı geçmiş: bir günün saatleri ya da son 7/30 gün.
struct StatsView: View {
    let monitor: PostureMonitor

    private enum Range: String, CaseIterable { case day = "Gün", week = "Hafta", month = "Ay" }

    @State private var range = Range.day
    @State private var day = Date.now
    @State private var selected: Date?

    private var calendar: Calendar { .current }
    private var isToday: Bool { calendar.isDateInToday(day) }

    /// Çubuk, tarih ve dakika; seçili aralığa göre saatlik ya da günlük.
    private var bars: [(date: Date, minutes: Double)] {
        switch range {
        case .day: monitor.hourlyMinutes(on: day).map { ($0.hour, $0.minutes) }
        case .week: monitor.recentDays(7, endingAt: .now)
        case .month: monitor.recentDays(30, endingAt: .now)
        }
    }

    private var unit: Calendar.Component { range == .day ? .hour : .day }

    var body: some View {
        let bars = bars
        // Gün görünümünde toplam günlük kayıttan: saatlik kayıt sonradan başladığı için eksik olabilir.
        let total = range == .day ? monitor.slouchMinutes(on: day) : bars.reduce(0) { $0 + $1.minutes }
        let hoursMissing = range == .day && total - bars.reduce(0) { $0 + $1.minutes } >= 1
        VStack(alignment: .leading, spacing: 16) {
            Picker("Aralık", selection: $range) {
                ForEach(Range.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            header(total: total, bars: bars)

            Chart(bars, id: \.date) { bar in
                BarMark(x: .value("Zaman", bar.date, unit: unit), y: .value("Dakika", bar.minutes))
                    .foregroundStyle(isSelected(bar.date) || selected == nil ? Color.orange : .orange.opacity(0.35))
                    .cornerRadius(3)
            }
            .chartXSelection(value: $selected)
            .chartYScale(domain: 0...max(range == .day ? 10 : 30, bars.map(\.minutes).max() ?? 0))
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel { if let m = value.as(Double.self) { Text("\(Int(m)) dk") } }
                }
            }
            .chartXAxis { xAxis }
            .frame(height: 220)
            .accessibilityLabel(range == .day ? String(localized: "Saatlere göre kambur dakikalar") : String(localized: "Günlere göre kambur dakikalar"))

            if hoursMissing {
                Label("Saat dağılımı bu sürümle tutulmaya başladı; bu günün bir kısmı sadece toplamda var.",
                      systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(selectionText(bars: bars) ?? String(localized: "Bir çubuğun üstüne gel, ayrıntısı burada görünür."))
                .font(.callout)
                .foregroundStyle(selected == nil ? .secondary : .primary)
                .monospacedDigit()
        }
        .padding(20)
        .frame(width: 560)
        .onChange(of: range) { selected = nil }
        .onChange(of: day) { selected = nil }
    }

    @ViewBuilder
    private func header(total: Double, bars: [(date: Date, minutes: Double)]) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.weight(.semibold))
                Text(summary(total: total, bars: bars))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            if range == .day {
                HStack(spacing: 4) {
                    Button { shiftDay(-1) } label: { Image(systemName: "chevron.left") }
                        .help("Önceki gün")
                    Button("Bugün") { day = .now }.disabled(isToday)
                    Button { shiftDay(1) } label: { Image(systemName: "chevron.right") }
                        .disabled(isToday)
                        .help("Sonraki gün")
                }
                .controlSize(.small)
            }
        }
    }

    private var title: String {
        switch range {
        case .day: isToday ? String(localized: "Bugün") : day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        case .week: String(localized: "Son 7 gün")
        case .month: String(localized: "Son 30 gün")
        }
    }

    private func summary(total: Double, bars: [(date: Date, minutes: Double)]) -> String {
        let totalText = String(localized: "Toplam \(Int(total.rounded())) dk kambur")
        if range == .day {
            guard let worst = bars.max(by: { $0.minutes < $1.minutes }), worst.minutes >= 1 else { return totalText }
            return String(localized: "\(totalText) · en kötü saat \(hourRange(worst.date))")
        }
        return String(localized: "\(totalText) · günde ortalama \(Int((total / Double(bars.count)).rounded())) dk")
    }

    private func selectionText(bars: [(date: Date, minutes: Double)]) -> String? {
        guard let selected, let bar = bars.first(where: { isSelected($0.date, selected) }) else { return nil }
        // Bir dakikanın altı "0 dk" görünüp yanıltmasın.
        let amount = bar.minutes > 0 && bar.minutes < 1
            ? String(localized: "\(Int((bar.minutes * 60).rounded())) sn")
            : String(localized: "\(Int(bar.minutes.rounded())) dk")
        return range == .day
            ? String(localized: "\(hourRange(bar.date)) arası · \(amount) kambur")
            : String(localized: "\(bar.date.formatted(.dateTime.weekday(.wide).day().month(.wide))) · \(amount) kambur")
    }

    private func isSelected(_ date: Date) -> Bool {
        guard let selected else { return false }
        return isSelected(date, selected)
    }

    private func isSelected(_ date: Date, _ selected: Date) -> Bool {
        calendar.isDate(date, equalTo: selected, toGranularity: unit)
    }

    private func hourRange(_ start: Date) -> String {
        let end = calendar.date(byAdding: .hour, value: 1, to: start)!
        let f = Date.FormatStyle().hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        return "\(start.formatted(f))–\(end.formatted(f))"
    }

    private func shiftDay(_ days: Int) {
        day = calendar.date(byAdding: .day, value: days, to: day)!
    }

    private var xAxis: some AxisContent {
        switch range {
        case .day:
            AxisMarks(values: .stride(by: .hour, count: 3)) {
                AxisValueLabel(format: .dateTime.hour(.twoDigits(amPM: .omitted)))
            }
        case .week:
            AxisMarks(values: .stride(by: .day)) {
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
            }
        case .month:
            AxisMarks(values: .stride(by: .day, count: 5)) {
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
    }
}
