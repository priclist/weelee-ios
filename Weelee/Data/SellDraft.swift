import Foundation
import UIKit

/// The sell form in progress, saved on this phone after every change.
struct SellDraft: Codable, Hashable {
    var step = 0
    var category: SellCategory?
    var year = "", make = "", model = "", variant = "", mileage = "", colour = ""
    var fuel: String?, gearbox: String?, condition: String?
    var hasPapers: Bool?, warranty: Bool?, financed: Bool?, isOwner: Bool?
    var settlement = ""
    /// What Weelee's own form also asks for.
    var ownedFor: String?, serviceHistory: String?
    var damage = "", plate = "", phone = "", whatsapp = "", price = ""
    /// Set once Weelee has accepted the car, so it is never sent to them twice.
    var atWeelee: Bool?
    var name = "", email = "", location = ""
    var when: String?
    var alsoBuying = false
    /// File names of photos saved in the app's documents folder.
    var photos: [Slot: String] = [:]

    static let reviewStep = 5
    static let stepLabels = ["Step 1 of 4 · Category", "Step 2 of 4 · Make and model", "Step 3 of 4 · Car details", "Step 3 of 4 · Photos", "Step 4 of 4 · About you"]
    static let filledBars = [1, 2, 3, 3, 4]

    static let ownedOptions = ["0 to 6 Months", "6 Months to 1 Year", "1 to 2 Years", "2 to 5 Years", "5 Years +"]
    /// Our wording, and what to look for on Weelee's form, which adds the make to some of these.
    static let histories: [(label: String, pattern: String)] = [
        ("Full, at the dealer", "^Full(?!.*Independent)"), ("Full, dealer and independent", "^Full.*Independent"),
        ("Partial", "^Partial"), ("None", "^No "),
    ]

    var started: Bool { step > 0 }

    /// The first thing still missing on a step, or nil when it is complete.
    func missing(on step: Int, thisYear: Int = Calendar.current.component(.year, from: .now)) -> String? {
        switch step {
        case 0:
            return category == nil ? "Choose what you’re selling." : nil
        case 1:
            guard let y = Format.number(year), y >= 1950, y <= thisYear + 1 else { return "Enter the year, like 2022." }
            if make.trimmed.isEmpty { return "Enter the make." }
            return model.trimmed.isEmpty ? "Enter the model." : nil
        case 2:
            guard let km = Format.number(mileage) else { return "Enter the mileage." }
            if km > 2_000_000 { return "Check the mileage. It looks too high." }
            if colour.trimmed.isEmpty { return "Enter the colour." }
            if fuel == nil || gearbox == nil || condition == nil { return "Choose the fuel, gearbox and condition." }
            if serviceHistory == nil || ownedFor == nil { return "Choose the service history and how long you’ve owned it." }
            return [hasPapers, warranty, financed, isOwner].contains { $0 == nil } ? "Answer the four yes or no questions." : nil
        case 4:
            if name.trimmed.split(whereSeparator: \.isWhitespace).count < 2 { return "Enter your name and surname." }
            if Self.localPhone(phone) == nil { return "Enter a South African cellphone number, like 082 000 0000." }
            if !whatsapp.trimmed.isEmpty && Self.localPhone(whatsapp) == nil { return "Check the WhatsApp number, or leave it empty." }
            if email.trimmed.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) == nil { return "Enter your email address." }
            if location.trimmed.isEmpty { return "Tell us where the car is." }
            return when == nil ? "Choose when you want to sell." : nil
        default:
            return nil
        }
    }

    /// 0821234567, however it was typed, or nil when it isn't a South African cellphone number.
    static func localPhone(_ value: String) -> String? {
        var digits = value.filter(\.isNumber)
        if digits.hasPrefix("0027") { digits = "0" + digits.dropFirst(4) } else if digits.hasPrefix("27") { digits = "0" + digits.dropFirst(2) }
        return digits.range(of: #"^0[6-8]\d{8}$"#, options: .regularExpression) != nil ? digits : nil
    }

    var request: API.NewSell {
        API.NewSell(category: category, year: Format.number(year), make: make, model: model, variant: variant,
                    mileageKm: Format.number(mileage), colour: colour, fuel: fuel, gearbox: gearbox, condition: condition,
                    hasPapers: hasPapers, warranty: warranty, isOwner: isOwner, financed: financed,
                    settlement: financed == true ? Format.number(settlement) : nil,
                    name: name, email: email, location: location, when: when, alsoBuying: alsoBuying)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Photos for the sell draft, kept as JPEG files in the app's documents folder.
enum SellPhotos {
    private static var folder: URL {
        let url = URL.documentsDirectory.appending(path: "sell-photos", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func url(_ name: String) -> URL { folder.appending(path: name) }

    /// Shrinks and saves a photo, returning its file name.
    static func save(_ image: UIImage, slot: Slot) -> String? {
        guard let data = jpeg(image) else { return nil }
        let name = "\(slot.rawValue)-\(UUID().uuidString.prefix(8)).jpg"
        do { try data.write(to: url(name)) } catch { return nil }
        return name
    }

    static func jpeg(_ image: UIImage, longestSide: CGFloat = 1600) -> Data? {
        let scale = min(1, longestSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.7)
    }

    static func data(_ name: String) -> Data? { try? Data(contentsOf: url(name)) }

    static func removeAll() { try? FileManager.default.removeItem(at: folder) }
}

/// Sends the car first, then its photos. A photo that fails can be added again from the car's page.
func submitSell(_ draft: SellDraft) async throws -> (sell: SellRequest, failedPhotos: Int) {
    let sell = try await API.shared.sell(draft.request)
    var failed = 0
    await withTaskGroup(of: Bool.self) { group in
        for (slot, name) in draft.photos {
            group.addTask {
                guard let data = await SellPhotos.data(name) else { return false }
                do { try await API.shared.uploadSellPhoto(sellId: sell.id, slot: slot, jpeg: data); return true } catch { return false }
            }
        }
        for await ok in group where !ok { failed += 1 }
    }
    Session.shared.activityChanged()
    return (sell, failed)
}
