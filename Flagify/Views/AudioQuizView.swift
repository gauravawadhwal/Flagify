import SwiftUI

/// Hands-free quiz: look at the flag, say the country out loud.
struct AudioQuizView: View {
    @State private var model = AudioQuizModel()
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(.systemTeal).opacity(0.22), Color(.systemBackground)],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                header
                if model.isRunning {
                    flagCard
                    statusArea
                    Spacer(minLength: 0)
                    controls
                } else {
                    Spacer()
                    startCard
                    Spacer()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .animation(.snappy, value: model.phase)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Speak")
                    .font(.largeTitle.bold())
                Text(model.isRunning ? "Question \(model.questionNumber)" : "Say the country out loud")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.isRunning {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(model.score)")
                        .font(.title.bold())
                        .foregroundStyle(.teal)
                        .contentTransition(.numericText())
                    Text("Score").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Start screen

    private var startCard: some View {
        VStack(spacing: 20) {
            Image(systemName: "mic.circle.fill")
                .font(.system(size: 88))
                .foregroundStyle(.teal)
            Text("Quickfire voice round")
                .font(.title2.bold())
            Text("A flag appears, you say the country. Guesses are recognized on-device and matched phonetically — get it right and it jumps straight to the next one.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if model.permissionDenied {
                permissionNotice
            }
            if model.unavailable {
                Text("Speech recognition isn't available on this device.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Button {
                Task { await model.start() }
            } label: {
                Label("Start", systemImage: "mic.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.teal)
            .padding(.top, 4)
        }
        .padding(24)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var permissionNotice: some View {
        VStack(spacing: 6) {
            Text("Microphone or speech access is off.")
                .font(.footnote)
                .foregroundStyle(.red)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.footnote)
        }
    }

    // MARK: - Flag

    private var flagCard: some View {
        Image(model.answer.code)
            .resizable()
            .scaledToFit()
            .padding(20)
            .frame(maxWidth: .infinity)
            .frame(height: 200)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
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
                    .foregroundStyle(.teal)
                    .symbolEffect(.variableColor.iterative, options: .repeating)
                Text(model.heard.isEmpty ? "Say the country" : "“\(model.heard)”")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(model.heard.isEmpty ? .secondary : .primary)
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
                if !model.heard.isEmpty {
                    Text("Heard: “\(model.heard)”")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        case .idle:
            EmptyView()
        }
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 12) {
            Button(role: .cancel) {
                model.stop()
            } label: {
                Label("Stop", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)

            Button {
                model.skip()
            } label: {
                Label("Skip", systemImage: "forward.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .disabled(model.phase != .listening)
        }
        .padding(.bottom, 8)
    }
}

#Preview {
    AudioQuizView()
}
