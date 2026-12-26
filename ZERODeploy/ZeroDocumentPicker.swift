import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Trình chọn tệp UIKit chuẩn với `asCopy: true`:
/// iOS tự sao chép tệp từ a-Shell / Tệp / iCloud sang sandbox tạm của ZERO DEPLOY trước khi trả về,
/// khắc phục hoàn toàn lỗi quyền đọc trên app cài qua ESign / SideStore / AltStore.
struct ZeroDocumentPicker: UIViewControllerRepresentable {
    let contentTypes: [UTType]
    let allowsMultipleSelection: Bool
    let onPicked: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPicked: onPicked)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = allowsMultipleSelection
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPicked: ([URL]) -> Void

        init(onPicked: @escaping ([URL]) -> Void) {
            self.onPicked = onPicked
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard !urls.isEmpty else { return }
            DispatchQueue.main.async {
                self.onPicked(urls)
            }
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            // Người dùng tự đóng hộp thoại
        }
    }
}
