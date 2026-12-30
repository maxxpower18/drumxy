import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// UIKit-backed UIDragInteraction handle for reliable cross-process AUv3 MIDI drag-and-drop
/// directly onto REM DAW / Logic Pro / Cubasis timelines (Requirement 9).
public struct MIDIDragHandle: UIViewRepresentable {
    public let label: String
    public let accent: Bool
    public let midiDataProvider: () -> (data: Data, fileName: String)

    public init(label: String = "DRAG MIDI",
                accent: Bool = true,
                midiDataProvider: @escaping () -> (data: Data, fileName: String)) {
        self.label = label
        self.accent = accent
        self.midiDataProvider = midiDataProvider
    }

    public func makeUIView(context: Context) -> MIDIDragContainerView {
        let view = MIDIDragContainerView()
        view.update(label: label, accent: accent, provider: midiDataProvider)
        return view
    }

    public func updateUIView(_ uiView: MIDIDragContainerView, context: Context) {
        uiView.update(label: label, accent: accent, provider: midiDataProvider)
    }
}

public final class MIDIDragContainerView: UIView, UIDragInteractionDelegate {
    private let titleLabel = UILabel()
    private let gripImageView = UIImageView()
    private var midiDataProvider: (() -> (data: Data, fileName: String))?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        isUserInteractionEnabled = true
        layer.cornerRadius = 4
        layer.borderWidth = 1

        let config = UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        gripImageView.image = UIImage(systemName: "line.3.horizontal.decrease.circle", withConfiguration: config)
        gripImageView.contentMode = .scaleAspectFit
        gripImageView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = UIFont.monospacedSystemFont(ofSize: 10, weight: .bold)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [gripImageView, titleLabel])
        stack.axis = .horizontal
        stack.spacing = 4
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            gripImageView.widthAnchor.constraint(equalToConstant: 12),
            gripImageView.heightAnchor.constraint(equalToConstant: 12)
        ])

        let drag = UIDragInteraction(delegate: self)
        drag.isEnabled = true
        addInteraction(drag)
    }

    private var lastAccent: Bool?

    public func update(label: String, accent: Bool, provider: @escaping () -> (data: Data, fileName: String)) {
        self.midiDataProvider = provider
        if titleLabel.text != label {
            titleLabel.text = label
            invalidateIntrinsicContentSize()
        }
        guard lastAccent != accent else { return }
        lastAccent = accent
        if accent {
            backgroundColor = UIColor(red: 0.576, green: 0.200, blue: 0.918, alpha: 0.22)
            layer.borderColor = UIColor(red: 0.576, green: 0.200, blue: 0.918, alpha: 0.95).cgColor
            titleLabel.textColor = UIColor(red: 0.95, green: 0.92, blue: 1.0, alpha: 1.0)
            gripImageView.tintColor = UIColor(red: 0.753, green: 0.518, blue: 0.988, alpha: 1.0)
        } else {
            backgroundColor = UIColor(red: 0.08, green: 0.08, blue: 0.11, alpha: 1.0)
            layer.borderColor = UIColor(red: 0.24, green: 0.21, blue: 0.32, alpha: 1.0).cgColor
            titleLabel.textColor = UIColor(red: 0.85, green: 0.85, blue: 0.90, alpha: 1.0)
            gripImageView.tintColor = UIColor(red: 0.65, green: 0.62, blue: 0.72, alpha: 1.0)
        }
    }

    public override var intrinsicContentSize: CGSize {
        let font = titleLabel.font ?? UIFont.monospacedSystemFont(ofSize: 10, weight: .bold)
        let textSize = (titleLabel.text as NSString?)?.size(withAttributes: [.font: font]) ?? CGSize(width: 60, height: 14)
        return CGSize(width: textSize.width + 34, height: 26)
    }

    // MARK: - UIDragInteractionDelegate

    public func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: UIDragSession) -> [UIDragItem] {
        guard let result = midiDataProvider?(), !result.data.isEmpty else {
            return []
        }

        let midiData = result.data
        let fileName = result.fileName
        let itemProvider = NSItemProvider()
        itemProvider.suggestedName = fileName

        // Register BOTH file representation and raw data representation under UTType.midi ("public.midi-audio")
        // so every iPadOS DAW (REM DAW, Logic Pro, Cubasis, AUM, GarageBand) accepts the drop cleanly.
        itemProvider.registerFileRepresentation(
            forTypeIdentifier: UTType.midi.identifier,
            fileOptions: [],
            visibility: .all
        ) { completion in
            if let url = MIDIFileExporter.writeTemporaryMIDIFile(data: midiData, suggestedFileName: fileName) {
                completion(url, false, nil)
            } else {
                completion(nil, false, NSError(domain: "com.maxxpower18.drumxy", code: -1))
            }
            return nil
        }

        itemProvider.registerDataRepresentation(
            forTypeIdentifier: UTType.midi.identifier,
            visibility: .all
        ) { completion in
            completion(midiData, nil)
            return nil
        }

        let dragItem = UIDragItem(itemProvider: itemProvider)
        dragItem.localObject = fileName
        return [dragItem]
    }
}
