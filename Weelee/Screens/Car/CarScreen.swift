import SwiftUI

/// Everything about one car: photos, facts, cost, specs, and ways to get in touch.
struct CarScreen: View {
    let id: Int

    var body: some View {
        Loaded(id: id, load: { try await API.shared.car(id) }) { page, _ in
            CarPageView(car: page.car, similar: page.similar)
        }
    }
}

private struct CarPageView: View {
    let car: CarDetail
    let similar: [CarCard]

    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var photoIndex = 0
    @State private var showDescription = false
    @State private var viewerIndex: Int?

    private var allSpecs: [SpecGroup.Item] { car.specs.flatMap(\.items) }
    private var highlights: [SpecGroup.Item] {
        ["Cubic Capacity", "Kilowatts", "Fuel Tank Size", "CO2"].compactMap { label in allSpecs.first { $0.label == label } }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                gallery
                PageSection {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(car.name).font(.title2.bold())
                        Text([car.year.map(String.init), car.variant].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(.secondary)
                        Text("Stock no. \(car.stockNumber)").font(.footnote).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    FlowLayout(spacing: 8) {
                        fact("gauge.with.dots.needle.33percent", Format.km(car.mileageKm))
                        fact("gearshape", car.gearbox)
                        fact("fuelpump", car.fuel)
                        if let seats = car.seats { fact("person.2", "\(seats) seats") }
                        if let colour = car.colour { fact("paintpalette", colour) }
                    }
                    if let share = car.lowMileageShare {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Low mileage").fontWeight(.semibold).foregroundStyle(Color.weeleeSuccess)
                            Text("Fewer kilometres than \(share) in 10 cars on our floor.").font(.footnote)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Color.weeleeSuccessBg, in: .rect(cornerRadius: 12))
                    }
                }
                ThickDivider()
                PageSection(title: "What it could cost") {
                    if let monthly = car.monthly {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("From about").font(.footnote).foregroundStyle(.secondary)
                            Text("\(Format.rand(monthly)) per month").font(.title2.bold())
                            Text("Estimate only, subject to finance approval.").font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .overlay { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
                    }
                    WeeleeButton("Work out my repayment", kind: .outline) { navigator.push(.carFinance(car.id)) }
                }
                if !allSpecs.isEmpty {
                    ThickDivider()
                    PageSection(title: "Specifications") {
                        VStack(spacing: 0) {
                            ForEach(highlights, id: \.label) { KeyValueRow(label: Specs.label($0.label), value: Specs.value($0.label, $0.value)) }
                        }
                        WeeleeButton("See all \(allSpecs.count) specifications", kind: .outline) { navigator.push(.carSpecs(car.id)) }
                    }
                }
                if let description = car.description?.trimmed, !description.isEmpty {
                    ThickDivider()
                    PageSection(title: "About this car") {
                        Text(description).lineLimit(showDescription || description.count <= 220 ? nil : 5).textSelection(.enabled)
                        if description.count > 220 {
                            Button(showDescription ? "Read less" : "Read more") { withAnimation { showDescription.toggle() } }
                                .fontWeight(.semibold).tint(Color.weeleeLink)
                        }
                    }
                }
                ThickDivider()
                PageSection(title: "See it in person") {
                    let status = Branch.showroom.openStatus()
                    InfoRow(icon: "mappin.and.ellipse", title: Branch.showroom.name, detail: Branch.showroom.address) {
                        Text(status.label).font(.footnote).foregroundStyle(status.open ? Color.weeleeSuccess : .secondary)
                    }
                    WeeleeButton("Request a viewing", kind: .dark) { navigator.sheet = .book(car: car.id) }
                }
                ThickDivider()
                PageSection(title: "Buying with Weelee") {
                    Button { navigator.sheet = .sellNew } label: {
                        InfoRow(icon: "arrow.left.arrow.right", title: "Trade in your car", detail: "Put its value towards this one", showsChevron: true)
                    }
                    Button { navigator.push(.services) } label: {
                        InfoRow(icon: "creditcard", title: "Finance", detail: "ABSA, WesBank, MFC, Investec and more", showsChevron: true)
                    }
                    Button { navigator.push(.services) } label: {
                        InfoRow(icon: "checkmark.shield", title: "Insurance and warranty", detail: "Cover for your car and your repayments", showsChevron: true)
                    }
                }
                .buttonStyle(.plain)
                if !similar.isEmpty {
                    ThickDivider()
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Similar cars").font(.headline).padding(.horizontal, 16)
                        CarRow(cars: similar)
                    }
                    .padding(.vertical, 20)
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) { priceBar }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: URL(string: "https://weelee.co.za/used-cars-for-sale/")!,
                          message: Text("\(car.name) \(car.year.map(String.init) ?? ""), \(Format.rand(car.price)) at Weelee. Stock no. \(car.stockNumber).")) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share this car")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(store.isFavourite(car.id) ? "Remove from favourites" : "Save", systemImage: store.isFavourite(car.id) ? "heart.fill" : "heart") {
                    store.toggleFavourite(id: car.id, price: car.price)
                }
                .tint(store.isFavourite(car.id) ? Color.weeleeAccent : nil)
                .sensoryFeedback(.impact(weight: .light), trigger: store.isFavourite(car.id))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .tabBar)
        .onAppear { store.rememberView(car.id) }
        .fullScreenCover(item: Binding { viewerIndex.map(ViewerStart.init) } set: { viewerIndex = $0?.index }) { start in
            PhotoViewer(photos: car.photos, start: start.index)
        }
    }

    private var gallery: some View {
        Group {
            if car.photos.isEmpty {
                CarPhoto(path: nil).aspectRatio(1 / 0.7, contentMode: .fit)
            } else {
                TabView(selection: $photoIndex) {
                    ForEach(car.photos.indices, id: \.self) { i in
                        Button { viewerIndex = i } label: {
                            CarPhoto(path: car.photos[i], width: 900)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(car.name), photo \(i + 1) of \(car.photos.count). Opens all photos")
                        .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .aspectRatio(1 / 0.82, contentMode: .fit)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 110)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 8) {
                        Text("\(photoIndex + 1) of \(car.photos.count)")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .foregroundStyle(Color.weeleeInk)
                            .background(.white, in: .rect(cornerRadius: 6))
                        Spacer()
                        Button { navigator.push(.carPhotos(car.id)) } label: {
                            Label("All photos", systemImage: "square.grid.2x2").font(.footnote.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                    }
                    .padding(14)
                }
            }
        }
    }

    private func fact(_ icon: String, _ label: String) -> some View {
        Label(label, systemImage: icon)
            .font(.footnote)
            .padding(.horizontal, 11).padding(.vertical, 8)
            .background(Color.weeleeSurface, in: .rect(cornerRadius: 8))
    }

    private var priceBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Format.rand(car.price)).font(.title2.bold())
                if let monthly = car.monthly { Text("Est. \(Format.rand(monthly)) pm").font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer()
            WeeleeButton("Enquire") { navigator.sheet = .enquire(car: car.id) }.frame(width: 160)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
    }
}

private struct ViewerStart: Identifiable { let index: Int; var id: Int { index } }

/// Friendlier names and units for the specs the API sends.
enum Specs {
    private static let labels = [
        "Cubic Capacity": "Engine", "Kilowatts": "Power", "Fuel Tank Size": "Fuel tank", "No Of Doors": "Doors", "Wheel base": "Wheelbase",
        "Turbo Or SuperCharged": "Turbo or supercharged", "Cylinder layout and quantity": "Cylinders", "Front Tyre Size": "Front tyres", "Rear Tyre Size": "Rear tyres",
    ]
    static func label(_ label: String) -> String { labels[label] ?? label }
    static func value(_ label: String, _ value: String) -> String {
        let digits = !value.isEmpty && value.allSatisfy(\.isNumber)
        if label == "Cubic Capacity" && digits { return "\(value) cc" }
        if label == "Wheel base" && digits { return "\(value) mm" }
        if label == "Kilowatts" { return value.replacingOccurrences(of: "kw", with: "kW", options: .caseInsensitive) }
        return value
    }
}

#Preview {
    NavigationStack { CarPageView(car: .sample, similar: CarCard.samples).weeleeDestinations() }
        .environment(LocalStore.preview())
        .environment(Navigator())
}
