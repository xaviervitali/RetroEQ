import UIKit
import SwiftUI

// MARK: – tvOS Screen Saver Extension principal class
//
// HOW TO ADD THIS EXTENSION TO XCODE:
// 1. File → New → Target → "TV Screen Saver Extension"
// 2. Name: "RetroEQScreenSaver", bundle: com.xaviervitali.RetroEQ.screensaver
// 3. Enable App Group: group.com.xaviervitali.RetroEQ  (Signing & Capabilities)
//    for both this target AND the main RetroEQ target.
// 4. Add all shared Swift files (AudioAnalyzer, EQSettings, EQColorScheme,
//    VisualizerStyle, *View.swift, ScreenSaverView.swift) to this target's
//    "Compile Sources" build phase.
// 5. Set this file as the NSExtensionPrincipalClass in the extension's Info.plist.

final class ScreenSaverViewController: UIViewController {

    private let analyzer = AudioAnalyzer()
    private let settings = EQSettings()
    private var hostVC: UIHostingController<ScreenSaverView>?

    // MARK: – Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        embedScreenSaverView()
        Task { @MainActor in
            analyzer.startMonitoring()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        Task { @MainActor in
            analyzer.stopMonitoring()
        }
    }

    // MARK: – Embed SwiftUI view

    private func embedScreenSaverView() {
        let rootView = ScreenSaverView(analyzer: analyzer, settings: settings)
        let hvc = UIHostingController(rootView: rootView)

        addChild(hvc)
        view.addSubview(hvc.view)
        hvc.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hvc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hvc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hvc.view.topAnchor.constraint(equalTo: view.topAnchor),
            hvc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        hvc.didMove(toParent: self)
        self.hostVC = hvc
    }
}
