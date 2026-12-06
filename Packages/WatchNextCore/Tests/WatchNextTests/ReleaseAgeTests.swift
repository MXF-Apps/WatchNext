import Foundation
import Testing
import WatchNextCore

@Test(arguments: [
    (6, nil, nil), (7, "1 week ago", "1w"), (14, "2 weeks ago", "2w"),
    (15, "2+ weeks ago", "2+w"), (61, "2+ months ago", "2+mo"),
    (1_100, "3+ years ago", "3+y")
] as [(Int, String?, String?)])
func releaseAge(days: Int, full: String?, compact: String?) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let start = try #require(calendar.date(from: DateComponents(year: 2024, month: 1, day: 1)))
    let end = try #require(calendar.date(byAdding: .day, value: days, to: start))
    for (short, expected) in [(false, full), (true, compact)] {
        #expect(ReleaseAge.label(since: start, now: end, compact: short,
                                 calendar: calendar, locale: Locale(identifier: "en_US")) == expected)
    }
}

@Test(arguments: [
    "ar", "de", "en", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR",
    "ru", "tr", "zh-Hans", "zh-Hant"
])
func localizedReleaseAge(language: String) throws {
    let locale = Locale(identifier: language)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let start = try #require(calendar.date(from: DateComponents(year: 2024, month: 1, day: 1)))
    for (unit, relative, duration) in [
        (Calendar.Component.weekOfYear, Date.RelativeFormatStyle.Field.week, Date.ComponentsFormatStyle.Field.week),
        (.month, .month, .month), (.year, .year, .year)
    ] {
        let exact = try #require(calendar.date(byAdding: unit, value: 2, to: start))
        let later = try #require(calendar.date(byAdding: .day, value: 1, to: exact))
        for compact in [false, true] {
            let base = compact
                ? (start..<exact).formatted(Date.ComponentsFormatStyle(style: .narrow, locale: locale, calendar: calendar, fields: [duration]))
                : Date.AnchoredRelativeFormatStyle(anchor: start, allowedFields: [relative], locale: locale, calendar: calendar).format(exact)
            let age = try #require(ReleaseAge.label(since: start, now: later, compact: compact, calendar: calendar, locale: locale))
            if language == "ar" && !compact {
                #expect(age == base + " أو أكثر")
            } else {
                #expect(age.contains("+"))
                #expect(age.replacingOccurrences(of: "+", with: "") == base)
            }
        }
    }
}
