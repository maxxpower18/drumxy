import CoreAudioKit
import SwiftUI
import UIKit

/// AUv3 Extension principal view controller conforming to AUAudioUnitFactory.
@objc(DrumXYViewController)
public final class DrumXYViewController: AUViewController, AUAudioUnitFactory {

    private var audioUnit: DrumXYAudioUnit?
    private var viewModel: DrumXYViewModel?
    private var hostingController: UIHostingController<MainPluginView>?

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        overrideUserInterfaceStyle = .dark
        preferredContentSize = CGSize(width: 960, height: 640)
        attachSwiftUIIfReady()
    }

    public func createAudioUnit(with componentDescription: AudioComponentDescription) throws -> AUAudioUnit {
        let au = try DrumXYAudioUnit(componentDescription: componentDescription, options: [])
        self.audioUnit = au

        DispatchQueue.main.async { [weak self] in
            self?.attachSwiftUIIfReady()
        }

        return au
    }

    @MainActor
    private func attachSwiftUIIfReady() {
        guard isViewLoaded else { return }

        if let existingVM = viewModel {
            if let au = audioUnit, existingVM.audioUnit == nil {
                existingVM.bindAudioUnit(au)
            }
            return
        }

        let vm = DrumXYViewModel(audioUnit: audioUnit)
        self.viewModel = vm

        let rootView = MainPluginView(vm: vm)
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .black
        host.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        host.didMove(toParent: self)
        self.hostingController = host
    }
}
