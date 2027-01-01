#if DEBUG
import Foundation

/// Real cars from the local API, so previews look like the app. Photos load if weeleeapi is running.
extension CarCard {
    static let samples: [CarCard] = [
        CarCard(id: 81976, stockNumber: "SI-033152", make: "Mahindra", name: "Mahindra XUV3XO", variant: "XUV3XO 1.2T AX5 A/T", year: 2026, price: 282_500, monthly: 5085, mileageKm: 10_000, fuel: "Petrol", gearbox: "Automatic", body: "SUV", colour: "Grey", branch: "Centurion", photoCount: 17, photo: "/api/photos/81976/0?v=a45a5f68"),
        CarCard(id: 81975, stockNumber: "SI-033030", make: "Hyundai", name: "Hyundai Venue", variant: "VENUE 1.2 MOTION", year: 2022, price: 184_500, monthly: 3361, mileageKm: 50_000, fuel: "Petrol", gearbox: "Manual", body: "SUV", colour: "White", branch: "Centurion", photoCount: 17, photo: "/api/photos/81975/0?v=e4f6489c"),
        CarCard(id: 81974, stockNumber: "SI-033125", make: "Toyota", name: "Toyota Corolla", variant: "COROLLA 1.6 PRESTIGE CVT", year: 2014, price: 164_500, monthly: 3009, mileageKm: 126_000, fuel: "Petrol", gearbox: "Automatic", body: "Sedan", colour: "Silver", branch: "Centurion", photoCount: 17, photo: "/api/photos/81974/0?v=72c85fe7"),
        CarCard(id: 81973, stockNumber: "SI-033177", make: "Audi", name: "Audi A1", variant: "A1 SPORTBACK 1.0T FSi S STRONIC (25 TFSi)", year: 2018, price: 215_500, monthly: 3906, mileageKm: 72_000, fuel: "Petrol", gearbox: "Automatic", body: "Hatchback", colour: "White", branch: "Centurion", photoCount: 15, photo: "/api/photos/81973/0?v=bedf148d"),
    ]
    static let sample = samples[1]
}

extension CarDetail {
    static let sample: CarDetail = {
        let c = CarCard.sample
        return CarDetail(id: c.id, stockNumber: c.stockNumber, make: c.make, name: c.name, variant: c.variant, year: c.year, price: c.price,
                         monthly: c.monthly, mileageKm: c.mileageKm, fuel: c.fuel, gearbox: c.gearbox, body: c.body, colour: c.colour,
                         branch: c.branch, photoCount: 3, photo: c.photo, seats: 5,
                         description: "The 2022 Hyundai Venue 1.2 Motion is a smart, stylish compact SUV that blends everyday practicality with a confident, modern look. Its compact size makes it easy to manoeuvre through city traffic and tight parking spots.",
                         lowMileageShare: 8,
                         photos: ["/api/photos/81975/0?v=e4f6489c", "/api/photos/81975/1?v=84c1bae0", "/api/photos/81975/2?v=e6f66b0e"],
                         specs: [SpecGroup(title: "Engine", items: [.init(label: "Cubic Capacity", value: "1197"), .init(label: "Kilowatts", value: "61kw"), .init(label: "Fuel Tank Size", value: "45 L")])])
    }()
}

extension User {
    static let sample = User(phone: "082 000 0000", firstName: "Thandi", lastName: "Mokoena", email: "thandi@example.com", area: "Centurion, Gauteng", contactBy: .whatsApp, marketing: true, createdAt: "2026-03-14T09:00:00.000Z")
}

extension Enquiry {
    static let sample = Enquiry(id: 1, kind: .question, topic: "Is it available?", contactBy: .whatsApp, viewingAt: nil, createdAt: "2026-12-27T08:00:00.000Z", car: .sample, lastSender: .weelee, messages: [
        Message(id: 1, sender: .customer, body: "Hi, I’m interested in the Hyundai Venue (SI-033030). Is it still available?", createdAt: "2026-12-27T08:00:00.000Z"),
        Message(id: 2, sender: .weelee, body: "Hi Thandi, yes it is! Would you like to come and see it this week?", createdAt: "2026-12-27T08:20:00.000Z"),
    ])
}

extension SellRequest {
    static let sample = SellRequest(
        id: 1,
        details: SellDetails(category: .car, year: 2019, make: "Volkswagen", model: "Polo", variant: "1.0 TSI Comfortline", mileageKm: 68_000, colour: "White", fuel: "Petrol", gearbox: "Manual", condition: "Good", hasPapers: true, warranty: false, isOwner: true, financed: true, settlement: 90_000, name: "Thandi Mokoena", email: "thandi@example.com", location: "Centurion", when: "This month", alsoBuying: false),
        status: .contacted, createdAt: "2026-12-26T10:00:00.000Z", photos: [.front, .left],
        offers: [
            Offer(id: 1, amount: 185_000, buyer: "Weelee Buyers", validUntil: "2026-12-30T16:00:00.000Z", accepted: false, expired: false),
            Offer(id: 2, amount: 176_500, buyer: "Approved dealer", validUntil: "2026-12-29T16:00:00.000Z", accepted: false, expired: false),
        ])
}
#endif
