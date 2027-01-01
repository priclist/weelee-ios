import SwiftUI

/// A car photo from the API, with a grey stand-in while it loads or when there is none.
struct CarPhoto: View {
    let path: String?
    var width = 400
    var contentMode: ContentMode = .fill

    var body: some View {
        Color.weeleeSurface
            .overlay {
                if let url = API.shared.photoURL(path, width: width) {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.15))) { phase in
                        if let image = phase.image {
                            image.resizable().aspectRatio(contentMode: contentMode)
                        } else if phase.error != nil {
                            Image(systemName: "photo").foregroundStyle(.tertiary)
                        }
                    }
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: "camera")
                        Text("Photos coming soon").font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Saves or unsaves a car, with a light tap of feedback.
struct HeartButton: View {
    let id: Int
    let price: Int
    let name: String
    var size: CGFloat = 38

    @Environment(LocalStore.self) private var store

    var body: some View {
        let saved = store.isFavourite(id)
        Button {
            store.toggleFavourite(id: id, price: price)
        } label: {
            Image(systemName: saved ? "heart.fill" : "heart")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(saved ? Color.weeleeAccent : Color.weeleeInk)
                .frame(width: size, height: size)
                .background(.white, in: .circle)
                .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: saved)
        .accessibilityLabel(saved ? "Remove \(name) from favourites" : "Save \(name)")
    }
}

/// A narrow card for rows that scroll sideways.
struct CarSmallCard: View {
    let car: CarCard

    var body: some View {
        NavigationLink(value: Route.car(car.id)) {
            VStack(alignment: .leading, spacing: 8) {
                CarPhoto(path: car.photo)
                    .frame(width: 168, height: 112)
                    .clipShape(.rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 1) {
                    Text(car.name).fontWeight(.semibold).lineLimit(1)
                    Text(car.facts).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(Format.rand(car.price)).fontWeight(.semibold)
                    if let monthly = car.monthly {
                        Text("Est. \(Format.rand(monthly)) pm").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 168, alignment: .leading)
            .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(car.spoken)
        .overlay(alignment: .topTrailing) {
            HeartButton(id: car.id, price: car.price, name: car.name, size: 28)
        }
    }
}

/// A full-width card for result lists.
struct CarLargeCard: View {
    let car: CarCard
    var badge: String?

    private var label: String? { badge ?? (car.mileageKm <= 30_000 ? "Low mileage" : nil) }

    var body: some View {
        NavigationLink(value: Route.car(car.id)) {
            VStack(alignment: .leading, spacing: 0) {
                CarPhoto(path: car.photo, width: 900)
                    .aspectRatio(1.6, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        if car.photoCount > 0 {
                            Text(Format.plural(car.photoCount, "photo"))
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .foregroundStyle(Color.weeleeInk)
                                .background(.white, in: .rect(cornerRadius: 5))
                                .padding(12)
                        }
                    }
                VStack(alignment: .leading, spacing: 3) {
                    Text(car.name).font(.headline).lineLimit(1)
                    Text([car.year.map(String.init), car.variant].compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    HStack(spacing: 14) {
                        Fact(icon: "gauge.with.dots.needle.33percent", label: Format.km(car.mileageKm))
                        Fact(icon: "gearshape", label: car.gearbox)
                        Fact(icon: "fuelpump", label: car.fuel)
                    }
                    .padding(.top, 8)
                    HStack(alignment: .bottom, spacing: 12) {
                        if let label { Badge(label: label) }
                        Spacer(minLength: 0)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(Format.rand(car.price)).font(.headline)
                            if let monthly = car.monthly {
                                Text("Est. \(Format.rand(monthly)) pm").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.top, 10)
                }
                .padding(14)
            }
            .foregroundStyle(.primary)
            .background(Color(.systemBackground))
            .clipShape(.rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).stroke(Color.weeleeLine) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(car.spoken)\(label.map { ", \($0)" } ?? "")")
        .overlay(alignment: .topTrailing) {
            HeartButton(id: car.id, price: car.price, name: car.name).padding(6)
        }
    }

    private struct Fact: View {
        let icon: String
        let label: String
        var body: some View {
            Label(label, systemImage: icon).font(.footnote).labelStyle(FactLabelStyle())
        }
    }

    private struct FactLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 6) {
                configuration.icon.foregroundStyle(.secondary)
                configuration.title
            }
        }
    }
}

/// Photo, name and price on one line, for forms and lists.
struct CarLine: View {
    let car: CarCard

    var body: some View {
        HStack(spacing: 12) {
            CarPhoto(path: car.photo)
                .frame(width: 92, height: 68)
                .clipShape(.rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 1) {
                Text(car.name).fontWeight(.semibold).lineLimit(1)
                Text(car.facts).font(.footnote).foregroundStyle(.secondary)
                Text(Format.rand(car.price)).font(.footnote.weight(.semibold))
            }
            Spacer(minLength: 0)
        }
    }
}

/// A horizontal row of small car cards.
struct CarRow: View {
    let cars: [CarCard]

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(cars) { CarSmallCard(car: $0) }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
    }
}

#Preview("Cards", traits: .sizeThatFitsLayout) {
    NavigationStack {
        ScrollView {
            VStack(spacing: 16) {
                CarRow(cars: CarCard.samples)
                CarLargeCard(car: .sample).padding(.horizontal)
                CarLine(car: .sample).padding(.horizontal)
            }
        }
    }
    .environment(LocalStore.preview())
}
