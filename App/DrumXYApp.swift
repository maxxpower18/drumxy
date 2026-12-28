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
            // Standalone Preview Strip
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(DrumXYTheme.purpleBright)
                        .frame(width: 6, height: 6)
                    Text("AUv3 MIDI FX READY · LOAD \"maxxpower18: DrumXY\" BEFORE ONESHOT IN REM DAW")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                // Standalone tempo & visual transport preview
                HStack(spacing: 6) {
                    Button {
                        vm.currentTempo = max(50, vm.currentTempo - 5)
                    } label: {
                        Text("−")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .frame(width: 22, height: 22)
                            .background(DrumXYTheme.surface)
                            .cornerRadius(3)
                    }
                    .buttonStyle(.plain)

                    Text("\(Int(vm.currentTempo.rounded())) BPM")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textPrimary)
                        .frame(width: 56)

                    Button {
                        vm.currentTempo = min(240, vm.currentTempo + 5)
                    } label: {
                        Text("+")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .frame(width: 22, height: 22)
                            .background(DrumXYTheme.surface)
                            .cornerRadius(3)
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.toggleStandalonePreview()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: vm.standalonePlaying ? "stop.fill" : "play.fill")
                                .font(.system(size: 9))
                            Text(vm.standalonePlaying ? "STOP" : "PREVIEW")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(vm.standalonePlaying ? DrumXYTheme.purple : DrumXYTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DrumXYTheme.purple, lineWidth: 1)
                        )
                        .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(DrumXYTheme.surfaceSubtle)
            .overlay(Rectangle().fill(DrumXYTheme.hairline).frame(height: 1), alignment: .bottom)

            MainPluginView(vm: vm)
        }
        .background(DrumXYTheme.background)
    }
}
