import SwiftUI

/// Root AUv3 & Standalone plugin interface for DrumXY by maxxpower18.
public struct MainPluginView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @StateObject private var dropdownPresenter = M3DropdownPresenter()

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        GeometryReader { geo in
            let isCompact = geo.size.width < 660

            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    // Always-pinned Top Bar (survives AUv3 resizing in REM DAW)
                    TopBarView(vm: vm, isCompactWidth: isCompact)

                    // 20 Renameable Slots Strip (visible on Drummer & Sequencer workspaces)
                    if vm.activePage == .drummer || vm.activePage == .sequencer {
                        SlotStripView(vm: vm)
                    }

                    // Active Page Workspace
                    Group {
                        switch vm.activePage {
                        case .drummer:
                            DrummerView(vm: vm, availableWidth: geo.size.width)
                        case .sequencer:
                            SequencerView(vm: vm)
                        case .kitMap:
                            KitMapView(vm: vm)
                        case .song:
                            SongModeView(vm: vm)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Pure SwiftUI Material 3 Dropdown Overlay (instant single-tap, zero UIMenu AUv3 glitches)
                M3DropdownOverlay(presenter: dropdownPresenter, containerSize: geo.size)
            }
            .coordinateSpace(name: "DrumXYRoot")
            .environmentObject(dropdownPresenter)
            .background(DrumXYTheme.background)
            .preferredColorScheme(.dark)
            .onChange(of: vm.activePage) { _, _ in
                dropdownPresenter.dismiss()
            }
            .sheet(isPresented: $vm.showPresetSheet) {
                PresetSheetView(vm: vm)
            }
        }
    }
}
