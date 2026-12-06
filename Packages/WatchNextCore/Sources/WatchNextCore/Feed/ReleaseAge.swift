import Foundation

/// A single completed calendar unit for releases at least a week old.
public enum ReleaseAge {
    public static func label(
        since release: Date, now: Date = .now, compact: Bool = false,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> String? {
        let start = calendar.startOfDay(for: release)
        let end = calendar.startOfDay(for: now)
        let units: [(Calendar.Component, Date.RelativeFormatStyle.Field, Date.ComponentsFormatStyle.Field)] = [
            (.year, .year, .year), (.month, .month, .month), (.weekOfYear, .week, .week)
        ]
        for (unit, relativeField, durationField) in units {
            guard let count = calendar.dateComponents([unit], from: start, to: end).value(for: unit),
                  count > 0, let boundary = calendar.date(byAdding: unit, value: count, to: start)
            else { continue }

            let label = compact
                ? (start..<boundary).formatted(Date.ComponentsFormatStyle(
                    style: .narrow, locale: locale, calendar: calendar, fields: [durationField]
                ))
                : Date.AnchoredRelativeFormatStyle(
                    anchor: start, allowedFields: [relativeField], locale: locale, calendar: calendar
                ).format(boundary)
            guard boundary < end else { return label }
            // Some languages express singular or dual quantities without a numeral.
            guard let digits = label.range(of: count.formatted(.number.locale(locale))) else {
                if locale.language.languageCode == "ar" { return label + " أو أكثر" }
                return label + "+"
            }
            return label.replacingCharacters(in: digits, with: label[digits] + "+")
        }
        return nil
    }
}
