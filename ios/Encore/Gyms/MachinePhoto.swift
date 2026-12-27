import PhotosUI
import SwiftUI
import UIKit

/// The picture of a machine: the user's photo, or the figure of its exercise.
struct MachinePicture: View {
    let photo: Data?
    let exerciseID: String
    var isMoving = false

    var body: some View {
        if let photo, let image = UIImage(data: photo) {
            Rectangle().fill(.clear)
                .overlay { Image(uiImage: image).resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: Metrics.Radius.control))
                .accessibilityHidden(true)
        } else {
            ExerciseFigure(exerciseID: exerciseID, isOnDark: true, isMoving: isMoving)
        }
    }
}

/// Takes, chooses or removes the photo.
struct PhotoMenu: View {
    @Binding var photo: Data?
    @State private var isShooting = false
    @State private var isChoosing = false
    @State private var item: PhotosPickerItem?

    var body: some View {
        Menu {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take photo", systemImage: "camera") { isShooting = true }
            }
            Button("Choose photo", systemImage: "photo") { isChoosing = true }
            if photo != nil {
                Button("Remove photo", systemImage: "trash", role: .destructive) { photo = nil }
            }
        } label: {
            Label(photo == nil ? "Add photo" : "Change photo", systemImage: "camera").darkChip()
        }
        .photosPicker(isPresented: $isChoosing, selection: $item, matching: .images)
        .onChange(of: item) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    photo = Self.small(image)
                }
                self.item = nil
            }
        }
        .fullScreenCover(isPresented: $isShooting) {
            Camera { photo = Self.small($0) }.ignoresSafeArea()
        }
    }

    /// Small enough for hundreds of machines in one database. Drawing it again also drops the place it was taken.
    private static func small(_ image: UIImage) -> Data? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, 900 / longest)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }.jpegData(compressionQuality: 0.75)
    }
}

/// The camera of iOS.
private struct Camera: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onShot: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onShot: onShot) { dismiss() }
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onShot: (UIImage) -> Void
        private let onEnd: () -> Void

        init(onShot: @escaping (UIImage) -> Void, onEnd: @escaping () -> Void) {
            self.onShot = onShot
            self.onEnd = onEnd
        }

        func imagePickerController(
            _ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { onShot(image) }
            onEnd()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onEnd()
        }
    }
}
