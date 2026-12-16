import Foundation

/// Morning Skim (5:00 AM – 7:00 PM) or Night Skim (7:00 PM – 5:00 AM).
/// Both read the same cached brief; only the presentation changes, so night costs no API call.
nonisolated enum Edition: String, Sendable {
    case morning
    case night

    static let nightStartHour = 19
    static let nightEndHour = 5
    /// When a new brief arrives (matches FeedConfig.refreshHour in the app).
    static let newBriefHour = 7

    static func at(_ date: Date, calendar: Calendar = .current) -> Edition {
        let hour = calendar.component(.hour, from: date)
        return hour >= nightStartHour || hour < nightEndHour ? .night : .morning
    }

    var name: String { self == .morning ? "Morning Skim" : "Night Skim" }
    var symbol: String { self == .morning ? "sunrise" : "moon" }
    var wordLabel: String { self == .morning ? "New word" : "This morning's word" }

    /// The next time the edition flips (5:00 AM or 7:00 PM).
    static func nextSwitch(after date: Date, calendar: Calendar = .current) -> Date {
        nextTimes(after: date, hours: [nightEndHour, nightStartHour], calendar: calendar).first
            ?? date.addingTimeInterval(60 * 60)
    }

    /// Every moment in the next 24 hours when the widget should change:
    /// 5:00 AM (night ends), 7:00 AM (new brief) and 7:00 PM (night starts).
    static func widgetChangeTimes(after date: Date, calendar: Calendar = .current) -> [Date] {
        nextTimes(after: date, hours: [nightEndHour, newBriefHour, nightStartHour], calendar: calendar)
    }

    private static func nextTimes(after date: Date, hours: [Int], calendar: Calendar) -> [Date] {
        hours.compactMap { hour in
            calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: 0, second: 0),
                              matchingPolicy: .nextTime)
        }
        .sorted()
    }

    /// "Today" from midnight until 7:00 AM (the new Skim is later today), otherwise "Tomorrow".
    static func arrivalDay(on date: Date, calendar: Calendar = .current) -> String {
        calendar.component(.hour, from: date) < newBriefHour ? "Today" : "Tomorrow"
    }

    /// "7:00 AM": when the next brief arrives, formatted for the widget.
    static func arrivalTime(on date: Date, calendar: Calendar = .current) -> String {
        let time = calendar.date(bySettingHour: newBriefHour, minute: 0, second: 0, of: date) ?? date
        return time.formatted(date: .omitted, time: .shortened)
    }
}
