import Foundation

/// A car as it appears in lists.
struct CarCard: Codable, Hashable, Identifiable {
    let id: Int
    let stockNumber: String
    let make: String
    let name: String
    let variant: String
    let year: Int?
    let price: Int
    let monthly: Int?
    let mileageKm: Int
    let fuel: String
    let gearbox: String
    let body: String
    let colour: String?
    let branch: String?
    let photoCount: Int
    let photo: String?

    /// "2022 · 50 000 km"
    var facts: String { [year.map(String.init), Format.km(mileageKm)].compactMap { $0 }.joined(separator: " · ") }
    var spoken: String { "\(name), \(facts), \(Format.rand(price))" }
}

struct SpecGroup: Codable, Hashable {
    struct Item: Codable, Hashable {
        let label: String
        let value: String
    }
    let title: String
    let items: [Item]
}

/// Everything about one car, for its own page.
struct CarDetail: Codable, Hashable, Identifiable {
    let id: Int
    let stockNumber: String
    let make: String
    let name: String
    let variant: String
    let year: Int?
    let price: Int
    let monthly: Int?
    let mileageKm: Int
    let fuel: String
    let gearbox: String
    let body: String
    let colour: String?
    let branch: String?
    let photoCount: Int
    let photo: String?
    let seats: Int?
    let description: String?
    let lowMileageShare: Int?
    let photos: [String]
    let specs: [SpecGroup]

    var card: CarCard {
        CarCard(id: id, stockNumber: stockNumber, make: make, name: name, variant: variant, year: year, price: price,
                monthly: monthly, mileageKm: mileageKm, fuel: fuel, gearbox: gearbox, body: body, colour: colour,
                branch: branch, photoCount: photoCount, photo: photo)
    }
}

struct CarPage: Codable {
    let car: CarDetail
    let similar: [CarCard]
}

struct CarList: Codable {
    let total: Int
    let cars: [CarCard]
}

struct FilterOptions: Codable {
    struct Make: Codable, Hashable { let value: String; let name: String; let count: Int }
    struct Named: Codable, Hashable { let name: String; let count: Int }
    struct Price: Codable { let min: Int; let max: Int; let histogram: [Int] }
    let total: Int
    let minYear: Int
    let maxYear: Int
    let makes: [Make]
    let bodies: [Named]
    let colours: [Named]
    let price: Price
}

struct Suggestion: Codable, Hashable {
    struct Query: Codable, Hashable { let q: String?; let make: String }
    let label: String
    let query: Query
    let count: Int
}

enum ContactBy: String, Codable, CaseIterable, Identifiable {
    case whatsApp = "WhatsApp", call = "Call", email = "Email"
    var id: String { rawValue }
}

struct User: Codable, Hashable {
    var phone: String
    var firstName: String
    var lastName: String
    var email: String
    var area: String
    var contactBy: ContactBy
    var marketing: Bool
    var createdAt: String

    var fullName: String { "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces) }
    var initials: String { "\(firstName.prefix(1))\(lastName.prefix(1))".uppercased() }
}

enum EnquiryKind: String, Codable {
    case question, finance, viewing, callback
    var label: String {
        switch self {
        case .question: "Question"
        case .finance: "Finance"
        case .viewing: "Viewing"
        case .callback: "Call back"
        }
    }
}

enum Sender: String, Codable { case customer, weelee }

struct Message: Codable, Hashable, Identifiable {
    let id: Int
    let sender: Sender
    let body: String
    let createdAt: String
}

struct Enquiry: Codable, Hashable, Identifiable {
    let id: Int
    let kind: EnquiryKind
    let topic: String
    let contactBy: ContactBy
    let viewingAt: String?
    let createdAt: String
    let car: CarCard?
    let lastSender: Sender
    /// Only sent with a single enquiry, not in the activity list.
    let messages: [Message]?
}

enum Slot: String, Codable, CaseIterable, Identifiable {
    case front, back, left, right
    var id: String { rawValue }
    var label: String {
        switch self {
        case .front: "Front"
        case .back: "Back"
        case .left: "Left side"
        case .right: "Right side"
        }
    }
}

struct Offer: Codable, Hashable, Identifiable {
    let id: Int
    let amount: Int
    let buyer: String
    let validUntil: String
    let accepted: Bool
    let expired: Bool
}

enum SellCategory: String, Codable, CaseIterable, Identifiable {
    case car = "Car", bike = "Bike", truck = "Truck"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .car: "car.side"
        case .bike: "bicycle"
        case .truck: "truck.box"
        }
    }
}

struct SellDetails: Codable, Hashable {
    let category: SellCategory
    let year: Int
    let make: String
    let model: String
    let variant: String
    let mileageKm: Int
    let colour: String
    let fuel: String
    let gearbox: String
    let condition: String
    let hasPapers: Bool
    let warranty: Bool
    let isOwner: Bool
    let financed: Bool
    let settlement: Int?
    let name: String
    let email: String
    let location: String
    let when: String
    let alsoBuying: Bool
}

enum SellStatus: String, Codable {
    case sent, contacted, accepted, inspected, paid
    var label: String {
        switch self {
        case .sent: "Sent to Weelee"
        case .contacted: "In progress"
        case .accepted: "Offer accepted"
        case .inspected: "Inspected"
        case .paid: "Paid"
        }
    }
    var order: Int { [.sent, .contacted, .accepted, .inspected, .paid].firstIndex(of: self) ?? 0 }
}

struct SellRequest: Codable, Hashable, Identifiable {
    let id: Int
    let details: SellDetails
    let status: SellStatus
    let createdAt: String
    let photos: [Slot]
    let offers: [Offer]

    var openOffers: [Offer] { offers.filter { !$0.expired } }
    var deciding: Bool { status == .sent || status == .contacted }
}

struct Activity: Codable {
    let enquiries: [Enquiry]
    let sells: [SellRequest]

    /// Replies and offers waiting for an answer, shown on the Activity tab.
    var waiting: Int {
        enquiries.filter { $0.lastSender == .weelee }.count
            + sells.filter { $0.deciding && !$0.openOffers.isEmpty }.count
    }
}

extension String {
    /// Parses an API date, falling back to now so a bad value never crashes a screen.
    var apiDate: Date { Format.parseDate(self) ?? .now }
}
