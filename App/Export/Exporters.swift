import UIKit

/// CSV of every event for one baby.
@MainActor
enum CSVExporter {
    static func export(baby: Baby) throws -> URL {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        iso.timeZone = .current

        let header = [
            "type", "start", "end", "duration_min",
            "left_min", "right_min", "ended_on",
            "volume_ml", "bottle_content", "pump_left_ml", "pump_right_ml",
            "sleep_type", "diaper", "weight_kg", "length_cm", "head_cm",
            "medicine", "dose", "temperature_c", "note",
        ]
        var lines = [header.joined(separator: ",")]

        func num(_ v: Double, _ digits: Int = 1) -> String {
            v > 0 ? String(format: "%.\(digits)f", v) : ""
        }

        for e in Tracker.shared.allEvents(for: baby) {
            let row: [String] = [
                e.eventKind.rawValue,
                iso.string(from: e.start),
                e.endDate.map { iso.string(from: $0) } ?? "",
                e.eventKind.isTimed ? num(e.duration() / 60) : "",
                num(e.leftSeconds / 60), num(e.rightSeconds / 60),
                e.eventKind == .breastFeed ? (e.endingSide?.rawValue ?? "") : "",
                num(e.volumeML, 0), e.bottleContent ?? "", num(e.leftML, 0), num(e.rightML, 0),
                e.sleepType ?? "", e.diaperType ?? "",
                num(e.weightKg, 3), num(e.lengthCm), num(e.headCm),
                e.medicineName ?? "", e.dose ?? "", num(e.temperatureC), e.note ?? "",
            ]
            lines.append(row.map(escape).joined(separator: ","))
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(fileName(baby))-\(dateStamp()).csv")
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}

/// PDF summary for doctor visits: profile, growth, daily totals for the last 14 days, recent health notes.
@MainActor
enum PDFReportGenerator {
    static func export(baby: Baby, days: Int = 14) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 points
        let margin: CGFloat = 40
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(fileName(baby))-\(dateStamp()).pdf")

        let titleFont = UIFont.systemFont(ofSize: 22, weight: .bold)
        let headFont = UIFont.systemFont(ofSize: 14, weight: .semibold)
        let bodyFont = UIFont.systemFont(ofSize: 10)
        let boldBody = UIFont.systemFont(ofSize: 10, weight: .semibold)
        let gray = UIColor.darkGray

        let allEvents = Tracker.shared.allEvents(for: baby)
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        try renderer.writePDF(to: url) { ctx in
            var y: CGFloat = margin
            ctx.beginPage()

            func newPageIfNeeded(_ height: CGFloat) {
                if y + height > page.height - margin {
                    ctx.beginPage()
                    y = margin
                }
            }

            func text(_ string: String, font: UIFont, color: UIColor = .black, x: CGFloat = margin, width: CGFloat? = nil) -> CGFloat {
                let w = width ?? (page.width - x - margin)
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let rect = (string as NSString).boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                                             options: [.usesLineFragmentOrigin], attributes: attrs, context: nil)
                (string as NSString).draw(with: CGRect(x: x, y: y, width: w, height: rect.height),
                                          options: [.usesLineFragmentOrigin], attributes: attrs, context: nil)
                return ceil(rect.height)
            }

            // Header
            y += text(L("pdf.title %@", baby.displayName), font: titleFont)
            y += 4
            var info = [L("pdf.generated %@", Date().formatted(date: .long, time: .shortened))]
            if let birth = baby.birthDate {
                info.insert(L("pdf.born %@ %@", birth.formatted(date: .long, time: .omitted), Fmt.age(birthDate: birth)), at: 0)
            }
            y += text(info.joined(separator: "   "), font: bodyFont, color: gray)
            y += 20

            // Growth
            let growth = allEvents.filter { $0.eventKind == .growth }
            y += text(L("pdf.growth"), font: headFont)
            y += 6
            if growth.isEmpty {
                y += text(L("trends.noGrowth"), font: bodyFont, color: gray)
            } else {
                let cols: [CGFloat] = [margin, margin + 140, margin + 250, margin + 360]
                for (i, h) in [L("pdf.date"), L("growth.weight"), L("growth.length"), L("growth.head")].enumerated() {
                    _ = text(h, font: boldBody, x: cols[i], width: 110)
                }
                y += 16
                for g in growth.suffix(12) {
                    newPageIfNeeded(16)
                    let values = [
                        g.start.formatted(date: .abbreviated, time: .omitted),
                        g.weightKg > 0 ? Units.weight(g.weightKg) : "–",
                        g.lengthCm > 0 ? Units.length(g.lengthCm) : "–",
                        g.headCm > 0 ? Units.length(g.headCm) : "–",
                    ]
                    for (i, v) in values.enumerated() { _ = text(v, font: bodyFont, x: cols[i], width: 110) }
                    y += 14
                }
            }
            y += 20

            // Daily totals
            newPageIfNeeded(60)
            y += text(L("pdf.daily %lld", days), font: headFont)
            y += 6
            let cols: [CGFloat] = [margin, margin + 110, margin + 170, margin + 240, margin + 310, margin + 380, margin + 450]
            let headers = [L("pdf.date"), L("pdf.feeds"), L("pdf.breast"), L("pdf.bottle"), L("pdf.sleep"), L("pdf.wet"), L("pdf.dirty")]
            for (i, h) in headers.enumerated() { _ = text(h, font: boldBody, x: cols[i], width: 68) }
            y += 16
            for offset in 0..<days {
                guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
                newPageIfNeeded(16)
                let s = DaySummary.forDay(day, baby: baby)
                let values = [
                    day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                    "\(s.feeds)",
                    Fmt.duration(s.breastSeconds),
                    s.bottleML > 0 ? Units.volume(s.bottleML) : "–",
                    Fmt.duration(s.sleepSeconds),
                    "\(s.wet)",
                    "\(s.dirty)",
                ]
                for (i, v) in values.enumerated() { _ = text(v, font: bodyFont, x: cols[i], width: 68) }
                y += 14
            }
            y += 20

            // Health log
            let since = cal.date(byAdding: .day, value: -30, to: today) ?? today
            let health = allEvents.filter {
                [.medicine, .temperature, .note].contains($0.eventKind) && $0.start >= since
            }
            newPageIfNeeded(40)
            y += text(L("pdf.health"), font: headFont)
            y += 6
            if health.isEmpty {
                y += text(L("pdf.noHealth"), font: bodyFont, color: gray)
            } else {
                for e in health.reversed() {
                    newPageIfNeeded(28)
                    let line = "\(e.start.formatted(date: .abbreviated, time: .shortened))  ·  \(EventText.title(e))  \(EventText.detail(e))"
                    y += text(line, font: bodyFont)
                    y += 4
                }
            }
        }
        return url
    }
}

private func fileName(_ baby: Baby) -> String {
    let allowed = CharacterSet.alphanumerics
    let name = String(baby.displayName.unicodeScalars.filter { allowed.contains($0) })
    return name.isEmpty ? "NurseNap" : "NurseNap-\(name)"
}

private func dateStamp() -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: Date())
}
