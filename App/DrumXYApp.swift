import SwiftUI

@main
struct DrumXYApp: App {
    @StateObject private var vm = DrumXYViewModel(audioUnit: nil)

    var body: some Scene {
        WindowGroup {
            StandaloneContainerView(vm: vm)
                .preferredColorScheme(.dark)
        }
    }
}

/// Standalone container for launching DrumXY on iPadOS directly (registers AUv3 with iPadOS
/// so REM DAW immediately sees "maxxpower18: DrumXY" as an AUv3 MIDI FX plugin).
private struct StandaloneContainerView: View {
    @ObservedObject var vm: DrumXYViewModel

    var body: some View {
        VStack(spacing: 0) {
            // Standalone Preview Strip (Material 3 Dark)
            HStack(spacing: 12) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(DrumXYTheme.primary)
                        .frame(width: 7, height: 7)
                    Text("AUv3 MIDI FX ready · Load “maxxpower18: DrumXY” before OneShot in REM DAW")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .lineLimit(1)
                }

                Spacer()

                // Standalone tempo & visual transport preview
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
                        Button {
                            vm.currentTempo = max(50, vm.currentTempo - 5)
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(.plain)

                        Text("\(Int(vm.currentTempo.rounded())) BPM")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundColor(DrumXYTheme.onSurface)
                            .frame(width: 62)

                        Button {
                            vm.currentTempo = min(240, vm.currentTempo + 5)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 4)
                    .background(DrumXYTheme.surfaceContainer)
                    .clipShape(Capsule())

                    Button {
                        vm.toggleStandalonePreview()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: vm.standalonePlaying ? "stop.fill" : "play.fill")
                                .font(.system(size: 10))
                            Text(vm.standalonePlaying ? "Stop" : "Preview")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(vm.standalonePlaying ? DrumXYTheme.onPrimary : DrumXYTheme.onSecondaryContainer)
                        .padding(.horizontal, 13)
                        .frame(height: 28)
                        .background(vm.standalonePlaying ? DrumXYTheme.primary : DrumXYTheme.secondaryContainer)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(DrumXYTheme.surfaceBar)
            .overlay(Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1), alignment: .bottom)

            MainPluginView(vm: vm)
        }
        .background(DrumXYTheme.background)
    }
}
