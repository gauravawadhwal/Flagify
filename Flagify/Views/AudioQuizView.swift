import SwiftUI

/// Hands-free quiz: look at the flag, say the country out loud.
/// Rendered inside `ContentView`, which supplies the background and the tabs.
struct AudioQuizView: View {
    let model: AudioQuizModel
    @Binding var difficulty: Difficulty
    @Environment(\.openURL) private var openURL

    var body: some View {
        FitOrScroll {
            VStack(spacing: 16) {
                GameHeader(
                    title: model.isRunning ? "Question \(model.questionNumber)" : "Voice round",
                    subtitle: "Say the country out loud",
                    score: model.isRunning ? model.score : nil,
                    difficulty: $difficulty, caption: \.caption
                )
                if model.isRunning {
                    VStack(spacing: 16) {
                        flagCard
                        // Room for the hints and a long guess, so the flag keeps its size.
                        statusArea
                            .frame(minHeight: 130, alignment: .top)
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    controls
                } else {
                    startCard
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .animation(.snappy, value: model.phase)
        .animation(.snappy, value: model.hintsTaken)
    }

    // MARK: - Start screen

    private var startCard: some View {
        VStack(spacing: 20) {
            Image(systemName: "mic.circle.fill")
                .font(.system(size: 84))
                .foregroundStyle(.tint)
            Text("Quickfire voice round")
                .font(.title2.bold())
            Text("A flag appears, you say the country. Guesses are recognized on your device where possible and matched phonetically — get it right and it jumps straight to the next one.")
                .font(.callout)
                .foregroundStyle(Color.quietText)
                .multilineTextAlignment(.center)

            if model.permissionDenied { permissionNotice }
            if model.unavailable {
                Text("Speech recognition isn't available right now.")
                    .font(.footnote).foregroundStyle(.red)
            }

            PrimaryButton(title: "Start", icon: "mic.fill") {
                Task { await model.start() }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var permissionNotice: some View {
        VStack(spacing: 6) {
            Text("Microphone or speech access is off.")
                .font(.footnote).foregroundStyle(.red)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.footnote)
        }
    }

    // MARK: - Flag

    private var flagCard: some View {
        FlagCard(code: model.answer.code, border: borderColor, borderWidth: 2)
            .accessibilityElement()
            .accessibilityLabel(FlagDetail(country: model.answer, revealsName: false).accessibilityLabel)
            .id(model.answer)
            .transition(.scale.combined(with: .opacity))
    }

    private var borderColor: Color {
        switch model.phase {
        case .correct: return .green
        case .wrong: return .red
        default: return .white.opacity(0.4)
        }
    }

    // MARK: - Status

    @ViewBuilder
    private var statusArea: some View {
        switch model.phase {
        case .listening:
            VStack(spacing: 10) {
                Label("Listening…", systemImage: "waveform")
                    .font(.headline)
                    .foregroundStyle(.tint)
                    .symbolEffect(.variableColor.iterative, options: .repeating)
                hints
                Text(model.heard.isEmpty ? "Say the country" : "“\(model.heard)”")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(model.heard.isEmpty ? Color.quietText : .primary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 34)
            }
        case .correct:
            Text("Correct! \(model.answer.flag)")
                .font(.title2.bold())
                .foregroundStyle(.green)
        case .wrong:
            VStack(spacing: 6) {
                Text("It was \(model.answer.flag) \(model.answer.name)")
                    .font(.title3.bold())
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                if !model.heard.isEmpty {
                    Text("Heard: “\(model.heard)”")
                        .font(.footnote).foregroundStyle(Color.quietText)
                }
            }
        case .idle:
            EmptyView()
        }
    }

    @ViewBuilder
    private var hints: some View {
        if let continent = model.continentHint {
            HStack(spacing: 8) {
                hint(continent.rawValue, icon: "globe")
                if let letter = model.letterHint {
                    hint("Starts with \(letter)", icon: "textformat")
                }
            }
            .transition(.scale.combined(with: .opacity))
        }
    }

    private func hint(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.yellow.opacity(0.25), in: Capsule())
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 12) {
            Button(role: .cancel) {
                model.stop()
            } label: {
                controlLabel("Stop", icon: "stop.fill")
            }

            Button {
                model.takeHint()
            } label: {
                controlLabel("Hint", icon: "lightbulb.fill")
            }
            .disabled(!model.canTakeHint)
            .accessibilityHint(model.hintsTaken == 0 ? "Shows the continent" : "Shows the first letter")

            Button {
                model.skip()
            } label: {
                controlLabel("Skip", icon: "forward.fill")
            }
            .disabled(model.phase != .listening)
        }
        .buttonStyle(.bordered)
        .padding(.bottom, 12)
    }

    private func controlLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
    }
}

#Preview {
    AudioQuizView(model: AudioQuizModel(), difficulty: .constant(.normal))
        .padding()
}
