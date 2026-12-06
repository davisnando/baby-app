#if DEBUG
import Foundation

/// Invented sample data for App Store screenshots and previews.
///
/// Launch with `-screenshotDemo` (debug builds only). The app then uses a separate local store
/// without iCloud, fills it with two weeks of realistic entries for a 7-week-old and leaves
/// a breastfeed running on the left side. Your own data is not touched.
@MainActor
enum DemoData {
    static func seedIfRequested() {
        guard AppConfig.isScreenshotDemo else { return }
        let tracker = Tracker.shared
        for baby in tracker.babies() { tracker.deleteBaby(baby) }

        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let baby = tracker.addBaby(name: "Mila", birthDate: cal.date(byAdding: .day, value: -49, to: today)!)

        // Fixed pseudo-random sequence, so every capture shows the same data.
        var seed: UInt64 = 42
        func rand(_ range: ClosedRange<Int>) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return range.lowerBound + Int((seed >> 33) % UInt64(range.count))
        }
        func at(_ day: Date, _ hour: Int, _ minute: Int) -> Date {
            cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }

        func breastFeed(_ start: Date, left: Int, right: Int, endedOn side: BreastSide) {
            let e = tracker.makeEvent(.breastFeed, baby: baby, at: start)
            e.leftSeconds = Double(left * 60)
            e.rightSeconds = Double(right * 60)
            e.breastLastSide = side
            e.endDate = start.addingTimeInterval(Double((left + right) * 60))
        }
        func sleep(_ start: Date, minutes: Int) {
            let e = tracker.makeEvent(.sleep, baby: baby, at: start)
            e.endDate = start.addingTimeInterval(Double(minutes * 60))
            e.sleep = SleepType.suggested(for: start)
        }
        func diaper(_ date: Date, _ type: DiaperType) {
            tracker.makeEvent(.diaper, baby: baby, at: date).diaper = type
        }
        func bottle(_ date: Date, ml: Double) {
            let e = tracker.makeEvent(.bottle, baby: baby, at: date)
            e.volumeML = ml
            e.bottle = .breastMilk
        }

        // Thirteen past days plus today up to now (Trends shows 14 days by default).
        // Feeds every 2.5–3.5 hours; the baby sleeps in the gaps between them.
        let runningFeedStart = now.addingTimeInterval(-7 * 60 - 12)
        var feedStarts: [Date] = []
        var minutes = -14 * 24 * 60 + rand(0...40)
        while true {
            let start = today.addingTimeInterval(Double(minutes * 60))
            guard start < runningFeedStart.addingTimeInterval(-100 * 60) else { break }
            feedStarts.append(start)
            minutes += rand(150...210)
        }
        var side: BreastSide = .left
        for (index, start) in feedStarts.enumerated() {
            let hour = cal.component(.hour, from: start)
            let feedMinutes: Int
            if hour == 11 || hour == 18 {
                bottle(start, ml: Double([90, 100, 110, 120][rand(0...3)]))
                feedMinutes = 15
            } else {
                let first = rand(8...14), second = rand(5...11)
                breastFeed(start, left: side == .left ? first : second, right: side == .left ? second : first,
                           endedOn: side.opposite)
                side = side.opposite
                feedMinutes = first + second
            }
            let feedEnd = start.addingTimeInterval(Double(feedMinutes * 60))
            diaper(feedEnd.addingTimeInterval(4 * 60), [.wet, .wet, .both, .dirty, .wet][rand(0...4)])

            let next = index + 1 < feedStarts.count ? feedStarts[index + 1] : runningFeedStart
            let sleepStart = feedEnd.addingTimeInterval(Double(rand(15...35) * 60))
            let sleepEnd = next.addingTimeInterval(-Double(rand(5...15) * 60))
            // Awake longer during the day, the last stretch before now included.
            let awakeExtra = (8..<19).contains(hour) ? rand(20...50) : 0
            let length = Int(sleepEnd.timeIntervalSince(sleepStart) / 60) - awakeExtra
            if length >= 30 { sleep(sleepStart, minutes: length) }
        }

        for offset in (0...13).reversed() {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            if at(day, 7, 40) < now {
                let pump = tracker.makeEvent(.pump, baby: baby, at: at(day, 7, 40))
                pump.leftML = Double(rand(55...75))
                pump.rightML = Double(rand(50...70))
            }
            if at(day, 8, 30) < now {
                let vitaminD = tracker.makeEvent(.medicine, baby: baby, at: at(day, 8, 30))
                vitaminD.medicineName = L("demo.vitaminD")
                vitaminD.dose = L("demo.vitaminD.dose")
            }
        }

        // Weekly weigh-ins since birth.
        for (week, kg) in [3.42, 3.31, 3.58, 3.91, 4.22, 4.55, 4.83, 5.10].enumerated() {
            let e = tracker.makeEvent(.growth, baby: baby,
                                      at: at(cal.date(byAdding: .day, value: -49 + week * 7, to: today)!, 10, 0))
            e.weightKg = kg
            if week == 7 { e.lengthCm = 57.5; e.headCm = 38.6 }
        }

        tracker.save()

        // A feed that is running right now, on the left side.
        tracker.startBreastFeed(baby: baby, side: .left, at: now.addingTimeInterval(-7 * 60 - 12))
    }
}
#endif
