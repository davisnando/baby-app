import UIKit
import SwiftUI
import Charts

/// Charts over the last 7, 14 or 30 days. The charts are SwiftUI (Swift Charts) inside a UIKit screen.
final class TrendsViewController: UIViewController {
    private var range = 14
    private var host: UIHostingController<TrendsView>?
    private let rangeControl = UISegmentedControl(items: ["7", "14", "30"])

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.background
        rangeControl.selectedSegmentIndex = 1
        rangeControl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.range = [7, 14, 30][self.rangeControl.selectedSegmentIndex]
            self.reload()
        }, for: .valueChanged)
        rangeControl.accessibilityLabel = L("trends.range")
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rangeControl)

        let host = UIHostingController(rootView: TrendsView(data: TrendsData()))
        host.view.backgroundColor = .clear
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        host.didMove(toParent: self)
        self.host = host

        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PersistenceController.dataChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: Units.changed, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    @objc private func reload() {
        guard let baby = Tracker.shared.currentBaby else {
            host?.rootView = TrendsView(data: TrendsData())
            return
        }
        host?.rootView = TrendsView(data: TrendsData.load(baby: baby, days: range))
    }
}

// MARK: - Data

struct DayPoint: Identifiable {
    var id: Date { day }
    let day: Date
    let breastFeeds: Int
    let bottles: Int
    let sleepHours: Double
    let wet: Int
    let dirty: Int
    let bottleVolume: Double
}

struct GrowthPoint: Identifiable {
    var id: Date { date }
    let date: Date
    let weight: Double
}

struct TrendsData {
    var days: [DayPoint] = []
    var growth: [GrowthPoint] = []
    var hasBaby = false

    @MainActor
    static func load(baby: Baby, days count: Int) -> TrendsData {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var data = TrendsData(hasBaby: true)
        for offset in stride(from: count - 1, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let s = DaySummary.forDay(day, baby: baby)
            data.days.append(DayPoint(
                day: day,
                breastFeeds: s.breastFeeds,
                bottles: s.bottles,
                sleepHours: s.sleepSeconds / 3600,
                wet: s.wet,
                dirty: s.dirty,
                bottleVolume: Units.displayVolume(s.bottleML)
            ))
        }
        data.growth = Tracker.shared.allEvents(for: baby)
            .filter { $0.eventKind == .growth && $0.weightKg > 0 }
            .map { GrowthPoint(date: $0.start, weight: Units.displayWeight($0.weightKg)) }
        return data
    }
}

// MARK: - Views

struct TrendsView: View {
    let data: TrendsData

    var body: some View {
        ScrollView {
            if !data.hasBaby {
                Text(L("trends.noBaby")).foregroundStyle(.secondary).padding()
            } else {
                VStack(spacing: 16) {
                    ChartCard(title: L("trends.feeds")) {
                        Chart(data.days) { point in
                            BarMark(x: .value("day", point.day, unit: .day), y: .value("count", point.breastFeeds))
                                .foregroundStyle(by: .value("type", EventKind.breastFeed.title))
                            BarMark(x: .value("day", point.day, unit: .day), y: .value("count", point.bottles))
                                .foregroundStyle(by: .value("type", EventKind.bottle.title))
                        }
                        .chartForegroundStyleScale([
                            EventKind.breastFeed.title: Color(Palette.feeding),
                            EventKind.bottle.title: Color(Palette.bottle),
                        ])
                    }
                    ChartCard(title: L("trends.sleep")) {
                        Chart(data.days) { point in
                            BarMark(x: .value("day", point.day, unit: .day), y: .value("hours", point.sleepHours))
                                .foregroundStyle(Color(Palette.sleep))
                        }
                    }
                    ChartCard(title: L("trends.diapers")) {
                        Chart(data.days) { point in
                            BarMark(x: .value("day", point.day, unit: .day), y: .value("count", point.wet))
                                .foregroundStyle(by: .value("type", DiaperType.wet.title))
                            BarMark(x: .value("day", point.day, unit: .day), y: .value("count", point.dirty))
                                .foregroundStyle(by: .value("type", DiaperType.dirty.title))
                        }
                        .chartForegroundStyleScale([
                            DiaperType.wet.title: Color(Palette.diaper),
                            DiaperType.dirty.title: Color(Palette.bottle),
                        ])
                    }
                    if data.days.contains(where: { $0.bottleVolume > 0 }) {
                        ChartCard(title: L("trends.bottleVolume %@", Units.volumeSymbol)) {
                            Chart(data.days) { point in
                                BarMark(x: .value("day", point.day, unit: .day), y: .value("volume", point.bottleVolume))
                                    .foregroundStyle(Color(Palette.bottle))
                            }
                        }
                    }
                    ChartCard(title: L("trends.weight %@", Units.weightSymbol)) {
                        if data.growth.isEmpty {
                            Text(L("trends.noGrowth"))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Chart(data.growth) { point in
                                LineMark(x: .value("date", point.date), y: .value("weight", point.weight))
                                    .foregroundStyle(Color(Palette.health))
                                PointMark(x: .value("date", point.date), y: .value("weight", point.weight))
                                    .foregroundStyle(Color(Palette.health))
                            }
                            .chartYScale(domain: .automatic(includesZero: false))
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct ChartCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Color(Palette.text))
            content()
                .frame(height: 180)
        }
        .padding(16)
        .background(Color(Palette.card), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
