import Foundation
import Testing
@testable import Weelee

/// The same checks as the Expo app's src/utils/logic.test.ts, so both apps agree.
@Suite struct LogicTests {
    private func plain(_ s: String) -> String { s.replacingOccurrences(of: "\u{00A0}", with: " ") }
    private func at(_ iso: String) throws -> Date { try #require(Format.parseDate(iso)) }

    @Test func moneyAndNumbers() {
        #expect(plain(Format.rand(1_329_500)) == "R1 329 500")
        #expect(plain(Format.km(50_000)) == "50 000 km")
        #expect(Format.number("R85 000") == 85_000)
        #expect(Format.number("abc") == nil)
        #expect(Format.plural(1, "car") == "1 car")
        #expect(Format.plural(3, "car") == "3 cars")
    }

    @Test func instalmentsMatchAKnownLoan() {
        #expect(Format.instalment(principal: 296_550, yearlyRate: 11.75, months: 72).rounded() == 5759)
        #expect(Format.instalment(principal: 7200, yearlyRate: 0, months: 72) == 100)
    }

    @Test func filtersBecomeAQueryACountAndATitle() {
        let filters = Filters(make: [], body: ["SUV"], gearbox: "Automatic", maxPrice: 350_000, sort: .newest)
        #expect(filters.query == "body=SUV&gearbox=Automatic&maxPrice=350000&sort=newest")
        #expect(filters.count == 3) // body, gearbox and price; an empty make list is not a filter
        #expect(plain(filters.title) == "SUVs under R350 000")
        #expect(filters.subtitle == "Automatic · Any year")
        #expect(Filters().title == "All cars")
        #expect(Filters(minPrice: 1, maxPrice: 2).count == 1)
    }

    @Test func theSameSearchGivesTheSameKeyWhateverTheSort() {
        let a = Filters(make: ["TOYOTA"], sort: .priceLow), b = Filters(make: ["TOYOTA"], sort: .newest)
        #expect(a.key == b.key)
        #expect(a.query != b.query)
        #expect(Filters(q: "polo & golf").query == "q=polo%20%26%20golf")
        #expect(Filters(make: ["A", "B"]).query == "make=A%2CB")
    }

    @Test func homeSectionFiltersAreRead() {
        let f = Filters(api: ["body": .string("SUV,Hatchback"), "maxPrice": .number(250_000), "sort": .string("newest")])
        #expect(f.body == ["SUV", "Hatchback"])
        #expect(f.maxPrice == 250_000)
        #expect(f.sort == .newest)
    }

    @Test func openingHoursUseSouthAfricanTime() throws {
        // Sunday 27 December 2026, 11:00, 21:00 and 07:00 in Johannesburg.
        let showroom = Branch.showroom
        let open = showroom.openStatus(now: try at("2026-12-27T09:00:00Z"))
        #expect(open.open)
        #expect(open.label == "Open today until 14:00")
        let evening = try at("2026-12-27T19:00:00Z"), early = try at("2026-12-27T05:00:00Z")
        #expect(showroom.openStatus(now: evening).label == "Opens tomorrow at 9:00")
        #expect(showroom.openStatus(now: early).label == "Opens today at 10:00")
    }

    @Test func viewingSlotsAreInTheFutureAndInsideOpeningHours() throws {
        let now = try #require(Format.parseDate("2026-12-31T14:30:00Z")) // Thursday 16:30, too late for a slot today
        let days = Branch.showroom.viewingDays(count: 7, now: now)
        #expect(days.count == 7)
        #expect(days.first?.day == 1) // rolls into January
        let calendar = Format.saCalendar
        for day in days {
            for time in day.times {
                let weekday = calendar.component(.weekday, from: time) - 1
                let hour = calendar.component(.hour, from: time)
                #expect(Branch.showroom.hours[weekday].contains(hour) && hour < Branch.showroom.hours[weekday].upperBound)
                #expect(time.timeIntervalSince(now) >= 2 * 3600)
            }
        }
        #expect(Branch.all.count == 5)
    }

    @Test func datesFromTheServerParseWithOrWithoutFractions() {
        #expect(Format.parseDate("2026-12-31T14:30:00.123Z") != nil)
        #expect(Format.parseDate("2026-12-31T14:30:00Z") != nil)
        #expect(Format.parseDate("yesterday") == nil)
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(Format.ago(now.addingTimeInterval(-30), now: now) == "Now")
        #expect(Format.ago(now.addingTimeInterval(-5 * 60), now: now) == "5 min")
        #expect(Format.ago(now.addingTimeInterval(-3 * 3600), now: now) == "3 h")
    }
}
