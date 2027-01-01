import Foundation

enum Sort: String, Codable, CaseIterable, Identifiable {
    case newest, priceLow = "price-low", priceHigh = "price-high", mileageLow = "mileage-low", yearNew = "year-new"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .newest: "Newest first"
        case .priceLow: "Price: low to high"
        case .priceHigh: "Price: high to low"
        case .mileageLow: "Mileage: low to high"
        case .yearNew: "Year: newest first"
        }
    }
}

/// What to search for. Mirrors the API's query parameters.
struct Filters: Codable, Hashable {
    var q: String?
    var make: [String]?
    var body: [String]?
    var fuel: [String]?
    var colour: [String]?
    var gearbox: String?
    var minPrice: Int?
    var maxPrice: Int?
    var minMonthly: Int?
    var maxMonthly: Int?
    var maxKm: Int?
    var minYear: Int?
    var minSeats: Int?
    var sort: Sort?

    /// Sorted "key=value" pairs, so the same search always gives the same string.
    var query: String {
        func list(_ values: [String]?) -> String? { values.flatMap { $0.isEmpty ? nil : $0.joined(separator: ",") } }
        let pairs: [(String, String?)] = [
            ("q", q.flatMap { $0.isEmpty ? nil : $0 }), ("make", list(make)), ("body", list(body)), ("fuel", list(fuel)),
            ("colour", list(colour)), ("gearbox", gearbox), ("minPrice", minPrice.map(String.init)),
            ("maxPrice", maxPrice.map(String.init)), ("minMonthly", minMonthly.map(String.init)),
            ("maxMonthly", maxMonthly.map(String.init)), ("maxKm", maxKm.map(String.init)),
            ("minYear", minYear.map(String.init)), ("minSeats", minSeats.map(String.init)), ("sort", sort?.rawValue),
        ]
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+,")
        return pairs
            .compactMap { key, value in value.map { "\(key)=\($0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0)" } }
            .sorted()
            .joined(separator: "&")
    }

    /// The same search, ignoring the sort order.
    var key: String { var f = self; f.sort = nil; return f.query }

    /// How many filters are on. A price range counts once, and sorting is not a filter.
    var count: Int {
        let groups: [Bool] = [
            !(make ?? []).isEmpty, !(body ?? []).isEmpty, !(fuel ?? []).isEmpty, !(colour ?? []).isEmpty,
            gearbox != nil, maxKm != nil, minYear != nil, minSeats != nil,
            minPrice != nil || maxPrice != nil, minMonthly != nil || maxMonthly != nil,
        ]
        return groups.filter { $0 }.count
    }

    /// Everything off, keeping the search text and sort order.
    var cleared: Filters { Filters(q: q, sort: sort) }

    private var priceLabel: String? {
        if let min = minPrice, let max = maxPrice { return "\(Format.rand(min)) to \(Format.rand(max))" }
        if let max = maxPrice { return "under \(Format.rand(max))" }
        if let min = minPrice { return "over \(Format.rand(min))" }
        if let max = maxMonthly { return "under \(Format.rand(max)) pm" }
        if let min = minMonthly, min > 0 { return "over \(Format.rand(min)) pm" }
        return nil
    }

    /// "SUVs under R350 000"
    var title: String {
        let plurals = ["SUV": "SUVs", "Bus": "Buses", "MPV": "MPVs"]
        let makes = make.flatMap { $0.isEmpty ? nil : $0.map(Self.titleCase).joined(separator: ", ") }
        let bodies = body.flatMap { $0.isEmpty ? nil : $0.map { plurals[$0] ?? "\($0)s" }.joined(separator: ", ") }
        let text = q.flatMap { $0.isEmpty ? nil : Self.titleCase($0) }
        let what = [makes, text, bodies].compactMap { $0 }.joined(separator: " ")
        let base = what.isEmpty ? "All cars" : what
        return priceLabel.map { "\(base) \($0)" } ?? base
    }

    /// "Automatic · Any year"
    var subtitle: String {
        [
            gearbox, fuel.flatMap { $0.isEmpty ? nil : $0.joined(separator: ", ") },
            minYear.map { "\($0) or newer" } ?? "Any year",
            maxKm.map { "Under \(Format.km($0))" }, minSeats.map { "\($0)+ seats" },
            colour.flatMap { $0.isEmpty ? nil : $0.joined(separator: ", ") },
        ].compactMap { $0 }.joined(separator: " · ")
    }

    static func titleCase(_ value: String) -> String {
        guard value.count > 3 else { return value }
        var result = ""
        var capitalizeNext = true
        for character in value.lowercased() {
            result.append(capitalizeNext ? Character(character.uppercased()) : character)
            capitalizeNext = character == " " || character == "-"
        }
        return result
    }

    static func showCars(_ total: Int?) -> String {
        guard let total else { return "Show cars" }
        return total == 0 ? "No cars match" : "Show \(Format.plural(total, "car"))"
    }

    /// The home screen's sections send their filters as plain query values.
    init(api raw: [String: JSONValue]) {
        func list(_ key: String) -> [String]? { raw[key]?.string.map { $0.split(separator: ",").map(String.init) } }
        q = raw["q"]?.string
        make = list("make")
        body = list("body")
        fuel = list("fuel")
        colour = list("colour")
        gearbox = raw["gearbox"]?.string
        minPrice = raw["minPrice"]?.int
        maxPrice = raw["maxPrice"]?.int
        minMonthly = raw["minMonthly"]?.int
        maxMonthly = raw["maxMonthly"]?.int
        maxKm = raw["maxKm"]?.int
        minYear = raw["minYear"]?.int
        minSeats = raw["minSeats"]?.int
        sort = raw["sort"]?.string.flatMap(Sort.init(rawValue:))
    }

    init(q: String? = nil, make: [String]? = nil, body: [String]? = nil, fuel: [String]? = nil, colour: [String]? = nil,
         gearbox: String? = nil, minPrice: Int? = nil, maxPrice: Int? = nil, minMonthly: Int? = nil, maxMonthly: Int? = nil,
         maxKm: Int? = nil, minYear: Int? = nil, minSeats: Int? = nil, sort: Sort? = nil) {
        self.q = q; self.make = make; self.body = body; self.fuel = fuel; self.colour = colour; self.gearbox = gearbox
        self.minPrice = minPrice; self.maxPrice = maxPrice; self.minMonthly = minMonthly; self.maxMonthly = maxMonthly
        self.maxKm = maxKm; self.minYear = minYear; self.minSeats = minSeats; self.sort = sort
    }
}

/// A loosely typed JSON value, for the few API fields that can be a string or a number.
enum JSONValue: Codable, Hashable {
    case string(String), number(Double), bool(Bool), null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else { self = .string(try container.decode(String.self)) }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var string: String? {
        switch self {
        case .string(let value): value
        case .number(let value): String(Int(value))
        default: nil
        }
    }
    var int: Int? {
        switch self {
        case .number(let value): Int(value)
        case .string(let value): Int(value)
        default: nil
        }
    }
}
