import PhotosUI
import SwiftUI
import UIKit

/// One of four photo tiles. Tapping asks whether to use the camera or the library.
struct PhotoSlotView<Picture: View>: View {
    let slot: Slot
    let hasPhoto: Bool
    var busy = false
    @ViewBuilder var picture: Picture
    let onPicked: (UIImage) -> Void

    @State private var asking = false
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var item: PhotosPickerItem?
    @State private var failed = false

    var body: some View {
        Button { asking = true } label: {
            VStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.weeleeSurface)
                        .strokeBorder(Color.weeleeMuted, style: StrokeStyle(lineWidth: hasPhoto ? 0 : 1, dash: [5]))
                    if hasPhoto { picture }
                    if busy {
                        ProgressView()
                    } else if !hasPhoto {
                        Image(systemName: "camera").font(.title2).foregroundStyle(.secondary)
                    }
                }
                .frame(height: 122)
                .clipShape(.rect(cornerRadius: 10))
                Text(slot.label).font(.footnote.weight(.semibold))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityLabel("\(hasPhoto ? "Change" : "Add") photo: \(slot.label)")
        .confirmationDialog(slot.label, isPresented: $asking) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take a photo") { showCamera = true }
            }
            Button("Choose from library") { showLibrary = true }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $showLibrary, selection: $item, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in if let image { onPicked(image) } }.ignoresSafeArea()
        }
        .onChange(of: item) { _, item in
            guard let item else { return }
            Task {
                // Loading as data converts iPhone HEIC photos into something UIImage can read.
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    onPicked(image)
                } else {
                    failed = true
                }
                self.item = nil
            }
        }
        .alert("That didn’t work", isPresented: $failed) {
            Button("OK") {}
        } message: {
            Text("We couldn’t open that photo. Please try another one.")
        }
    }
}

/// The system camera, for taking a photo of the car.
struct CameraPicker: UIViewControllerRepresentable {
    let onDone: (UIImage?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.onDone(info[.originalImage] as? UIImage)
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onDone(nil)
            parent.dismiss()
        }
    }
}
