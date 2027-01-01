import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// UIKit-backed UIDragInteraction handle for reliable cross-process AUv3 MIDI drag-and-drop
/// directly onto REM DAW / Logic Pro / Cubasis timelines (Requirement 9).
/// Styled as a Material 3 Filled Primary Pill (or Tonal Pill when accent == false).
public struct MIDIDragHandle: UIViewRepresentable {
    public let label: String
    public let accent: Bool
    public let midiDataProvider: () -> (data: Data, fileName: String)

    public init(label: String = "Drag MIDI",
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
        layer.cornerRadius = 15
        layer.masksToBounds = true
        layer.borderWidth = 0

        let config = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        gripImageView.image = UIImage(systemName: "arrow.up.and.down.and.arrow.left.and.right", withConfiguration: config)
        gripImageView.contentMode = .scaleAspectFit
        gripImageView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [gripImageView, titleLabel])
        stack.axis = .horizontal
        stack.spacing = 5
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),
            gripImageView.widthAnchor.constraint(equalToConstant: 13),
            gripImageView.heightAnchor.constraint(equalToConstant: 13)
        ])

        let drag = UIDragInteraction(delegate: self)
        drag.isEnabled = true
        addInteraction(drag)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height * 0.5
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
            // Material 3 Filled Primary (#D0BCFF) + onPrimary (#22005D)
            backgroundColor = UIColor(red: 0.816, green: 0.737, blue: 1.000, alpha: 1.0)
            titleLabel.textColor = UIColor(red: 0.133, green: 0.000, blue: 0.365, alpha: 1.0)
            gripImageView.tintColor = UIColor(red: 0.133, green: 0.000, blue: 0.365, alpha: 1.0)
        } else {
            // Material 3 Secondary Tonal Container (#332D41) + onSecondaryContainer (#E8DEF8)
            backgroundColor = UIColor(red: 0.200, green: 0.176, blue: 0.255, alpha: 1.0)
            titleLabel.textColor = UIColor(red: 0.910, green: 0.871, blue: 0.973, alpha: 1.0)
            gripImageView.tintColor = UIColor(red: 0.816, green: 0.737, blue: 1.000, alpha: 1.0)
        }
    }

    public override var intrinsicContentSize: CGSize {
        let font = titleLabel.font ?? UIFont.systemFont(ofSize: 12, weight: .semibold)
        let textSize = (titleLabel.text as NSString?)?.size(withAttributes: [.font: font]) ?? CGSize(width: 64, height: 15)
        return CGSize(width: textSize.width + 42, height: 30)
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
