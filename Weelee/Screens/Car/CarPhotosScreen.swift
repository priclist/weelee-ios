import SwiftUI

/// Every photo of a car in a grid.
struct CarPhotosScreen: View {
    let id: Int
    @State private var viewing: Int?

    var body: some View {
        Loaded(id: id, load: { try await API.shared.car(id) }) { page, _ in
            let photos = page.car.photos
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(photos.indices, id: \.self) { i in
                        Button { viewing = i } label: {
                            CarPhoto(path: photos[i]).aspectRatio(4 / 3, contentMode: .fit).clipShape(.rect(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Photo \(i + 1) of \(photos.count)")
                    }
                }
                .padding(12)
            }
            .navigationTitle(Format.plural(photos.count, "photo"))
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: Binding { viewing.map(PhotoIndex.init) } set: { viewing = $0?.value }) { start in
                PhotoViewer(photos: photos, start: start.value)
            }
        }
    }

    private struct PhotoIndex: Identifiable { let value: Int; var id: Int { value } }
}

/// Full-screen photos that swipe and zoom, with thumbnails along the bottom.
struct PhotoViewer: View {
    let photos: [String]
    @State private var index: Int
    @Environment(\.dismiss) private var dismiss

    init(photos: [String], start: Int) {
        self.photos = photos
        self.index = start
    }

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Text("\(index + 1) of \(photos.count)").fontWeight(.semibold)
                HStack {
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.headline) }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Close")
                    Spacer()
                }
            }
            .padding(.horizontal, 12)
            TabView(selection: $index) {
                ForEach(photos.indices, id: \.self) { i in
                    ZoomablePhoto(path: photos[i]).tag(i).accessibilityLabel("Photo \(i + 1)")
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(photos.indices, id: \.self) { i in
                            Button { withAnimation { index = i } } label: {
                                CarPhoto(path: photos[i])
                                    .frame(width: 74, height: 56)
                                    .clipShape(.rect(cornerRadius: 6))
                                    .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color.weeleeAccent, lineWidth: i == index ? 3 : 0) }
                                    .opacity(i == index ? 1 : 0.6)
                            }
                            .buttonStyle(.plain)
                            .id(i)
                            .accessibilityLabel("Show photo \(i + 1)")
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
                .onChange(of: index, initial: true) { _, i in withAnimation { proxy.scrollTo(i, anchor: .center) } }
            }
        }
        .padding(.vertical, 8)
        .foregroundStyle(.white)
        .background(Color.weeleeInk.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

/// Pinch to zoom, double-tap to zoom in or out.
private struct ZoomablePhoto: View {
    let path: String
    @State private var scale: CGFloat = 1
    @State private var settled: CGFloat = 1

    var body: some View {
        CarPhoto(path: path, width: 1280, contentMode: .fit)
            .aspectRatio(4 / 3, contentMode: .fit)
            .background(Color.weeleeInk)
            .scaleEffect(scale)
            .gesture(
                MagnifyGesture()
                    .onChanged { scale = min(4, max(1, settled * $0.magnification)) }
                    .onEnded { _ in settled = scale }
            )
            .onTapGesture(count: 2) {
                withAnimation(.snappy) { scale = scale > 1 ? 1 : 2.5; settled = scale }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Every specification, grouped.
struct CarSpecsScreen: View {
    let id: Int

    var body: some View {
        Loaded(id: id, load: { try await API.shared.car(id) }) { page, _ in
            List {
                ForEach(page.car.specs, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.items, id: \.label) { item in
                            LabeledContent(Specs.label(item.label), value: Specs.value(item.label, item.value))
                        }
                    }
                }
            }
            .navigationTitle("Specifications")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview("Viewer") {
    PhotoViewer(photos: CarDetail.sample.photos, start: 0)
}
