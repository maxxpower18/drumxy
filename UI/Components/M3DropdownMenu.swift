import SwiftUI

/// Single selectable row inside a Material 3 in-view dropdown menu.
public struct M3MenuOption: Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let isSelected: Bool
    public let action: () -> Void

    public init(id: String? = nil,
                title: String,
                subtitle: String? = nil,
                isSelected: Bool = false,
                action: @escaping () -> Void) {
        self.id = id ?? title
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.action = action
    }
}

/// Root-level presenter for pure SwiftUI Material 3 dropdown menus.
/// Eliminates iPadOS AUv3 UIMenu / UIContextMenuInteraction multi-tap bugs and
/// escapes ScrollView clipping while matching Material 3 Dark + Purple tokens 100%.
@MainActor
public final class M3DropdownPresenter: ObservableObject {
    @Published public var isPresented: Bool = false
    @Published public var anchorRect: CGRect = .zero
    @Published public var menuTitle: String? = nil
    @Published public var options: [M3MenuOption] = []

    public init() {}

    public func present(title: String? = nil, from rect: CGRect, options: [M3MenuOption]) {
        self.menuTitle = title
        self.anchorRect = rect
        self.options = options
        withAnimation(.easeOut(duration: 0.12)) {
            self.isPresented = true
        }
    }

    public func dismiss() {
        guard isPresented else { return }
        withAnimation(.easeOut(duration: 0.10)) {
            self.isPresented = false
        }
    }
}

/// Instant single-tap dropdown trigger that measures its exact frame in "DrumXYRoot" at tap time.
public struct M3MenuTrigger<Label: View>: View {
    @EnvironmentObject private var presenter: M3DropdownPresenter
    public let title: String?
    public let options: () -> [M3MenuOption]
    public let label: () -> Label

    public init(title: String? = nil,
                options: @escaping () -> [M3MenuOption],
                @ViewBuilder label: @escaping () -> Label) {
        self.title = title
        self.options = options
        self.label = label
    }

    public var body: some View {
        label()
            .overlay {
                GeometryReader { geo in
                    Button {
                        let rect = geo.frame(in: .named("DrumXYRoot"))
                        presenter.present(title: title, from: rect, options: options())
                    } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
    }
}

/// Root overlay host rendered above all pages inside MainPluginView.
public struct M3DropdownOverlay: View {
    @ObservedObject public var presenter: M3DropdownPresenter
    public let containerSize: CGSize

    public init(presenter: M3DropdownPresenter, containerSize: CGSize) {
        self.presenter = presenter
        self.containerSize = containerSize
    }

    public var body: some View {
        if presenter.isPresented {
            let maxMenuH = min(300, max(140, containerSize.height * 0.58))
            let rowH: CGFloat = 38
            let headerH: CGFloat = presenter.menuTitle != nil ? 28 : 0
            let naturalH = headerH + CGFloat(presenter.options.count) * (rowH + 2) + 14
            let menuH = min(maxMenuH, naturalH)
            let menuW = min(244, max(176, presenter.anchorRect.width + 48))

            let rawX = presenter.anchorRect.minX
            let clampedX = max(12, min(containerSize.width - menuW - 12, rawX))

            let spaceBelow = containerSize.height - presenter.anchorRect.maxY - 12
            let openBelow = (spaceBelow >= menuH) || (spaceBelow >= presenter.anchorRect.minY - 12)
            let clampedY: CGFloat = openBelow
                ? min(containerSize.height - menuH - 12, presenter.anchorRect.maxY + 6)
                : max(12, presenter.anchorRect.minY - menuH - 6)

            ZStack(alignment: .topLeading) {
                // Full-area instant dismiss scrim
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        presenter.dismiss()
                    }

                // Material 3 Elevated Dark Menu Card
                VStack(alignment: .leading, spacing: 2) {
                    if let title = presenter.menuTitle {
                        Text(title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(DrumXYTheme.onSurfaceMuted)
                            .padding(.horizontal, 12)
                            .padding(.top, 6)
                            .padding(.bottom, 4)
                    }

                    ScrollView(.vertical, showsIndicators: naturalH > maxMenuH) {
                        VStack(spacing: 2) {
                            ForEach(presenter.options) { option in
                                Button {
                                    option.action()
                                    presenter.dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(option.title)
                                                .font(.system(size: 13, weight: option.isSelected ? .semibold : .regular))
                                                .foregroundColor(option.isSelected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                                                .lineLimit(1)
                                            if let sub = option.subtitle {
                                                Text(sub)
                                                    .font(.system(size: 10.5))
                                                    .foregroundColor(option.isSelected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer(minLength: 6)
                                        if option.isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(DrumXYTheme.primary)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(height: rowH)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(option.isSelected ? DrumXYTheme.primaryContainer : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 6)
                    }
                }
                .frame(width: menuW, height: menuH)
                .background(DrumXYTheme.surfaceContainerHigh)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(DrumXYTheme.outlineVariant, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.65), radius: 20, x: 0, y: 8)
                .padding(.leading, clampedX)
                .padding(.top, clampedY)
            }
            .transition(.opacity)
        }
    }
}
