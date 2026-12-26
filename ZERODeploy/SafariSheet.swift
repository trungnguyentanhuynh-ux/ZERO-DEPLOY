import SwiftUI
import SafariServices
import UIKit

/// Cửa sổ Safari mini ngay trong app:
/// Dùng chung phiên đăng nhập & Face ID của Safari, đóng lại tự kích hoạt bắt Token từ bộ nhớ tạm.
struct SafariSheet: UIViewControllerRepresentable {
    let url: URL
    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let cfg = SFSafariViewController.Configuration()
        cfg.entersReaderIfAvailable = false
        cfg.barCollapsingEnabled = true

        let vc = SFSafariViewController(url: url, configuration: cfg)
        vc.preferredBarTintColor = UIColor(red: 20/255, green: 23/255, blue: 31/255, alpha: 1.0)
        vc.preferredControlTintColor = UIColor(red: 86/255, green: 214/255, blue: 248/255, alpha: 1.0)
        vc.dismissButtonStyle = .done
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let onFinish: () -> Void
        private var fired = false

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            guard !fired else { return }
            fired = true
            DispatchQueue.main.async {
                self.onFinish()
            }
        }
    }
}
