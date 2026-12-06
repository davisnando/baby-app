import Foundation

enum Fmt {
    /// "1h 05m", "12m", "45s" (localized abbreviations).
    static func duration(_ seconds: TimeInterval) -> String {
        let s = max(0, seconds)
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        if s < 60 {
            formatter.allowedUnits = [.second]
        } else if s < 3600 {
            formatter.allowedUnits = [.minute]
        } else {
            formatter.allowedUnits = [.hour, .minute]
        }
        formatter.zeroFormattingBehavior = .dropLeading
        return formatter.string(from: s) ?? ""
    }

    /// Clock-style "12:05" or "1:02:05", for running timers.
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    /// "2h 10m ago" style text for a past date.
    static func ago(_ date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return L("time.justNow") }
        if seconds >= 24 * 3600 {
            // "4d ago" rather than "98h 10m ago".
            let formatter = DateComponentsFormatter()
            formatter.unitsStyle = .abbreviated
            formatter.allowedUnits = [.day]
            return L("time.ago %@", formatter.string(from: seconds) ?? "")
        }
        return L("time.ago %@", duration(seconds))
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func day(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return L("day.today") }
        if cal.isDateInYesterday(date) { return L("day.yesterday") }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    /// Baby age: "5d", "6w 3d", "4m 2w", "1y 3m".
    static func age(birthDate: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let start = cal.startOfDay(for: birthDate)
        let today = cal.startOfDay(for: now)
        let days = cal.dateComponents([.day], from: start, to: today).day ?? 0
        if days < 0 { return "" }
        if days < 14 { return L("age.days %lld", days) }
        if days < 7 * 13 { return L("age.weeksDays %lld %lld", days / 7, days % 7) }
        let comps = cal.dateComponents([.year, .month, .day], from: start, to: today)
        let years = comps.year ?? 0, months = comps.month ?? 0
        if years == 0 { return L("age.monthsWeeks %lld %lld", months, (comps.day ?? 0) / 7) }
        return L("age.yearsMonths %lld %lld", years, months)
    }
}
