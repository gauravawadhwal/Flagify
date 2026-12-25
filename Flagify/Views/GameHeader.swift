import SwiftUI

/// The top line of every screen: what is being asked, the score if there is one, and the
/// difficulty button.
struct GameHeader: View {
    let title: String
    let subtitle: String
    var score: Int?
    @Binding var difficulty: Difficulty
    let caption: (Difficulty) -> String

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.bold())
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.quietText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let score {
                VStack(spacing: 0) {
                    Text("\(score)")
                        .font(.title2.bold())
                        .monospacedDigit()
                        .foregroundStyle(.tint)
                        .contentTransition(.numericText())
                    Text("Score")
                        .font(.caption)
                        .foregroundStyle(Color.quietText)
                }
                .accessibilityElement()
                .accessibilityLabel("Score")
                .accessibilityValue("\(score)")
            }

            DifficultyButton(difficulty: $difficulty, caption: caption)
        }
    }
}

/// Shows the current difficulty. Opens a list of all three and what each one means.
///
/// The list is a popover because a system menu can lose its second lines over the map,
/// which is always moving.
struct DifficultyButton: View {
    @Binding var difficulty: Difficulty
    let caption: (Difficulty) -> String
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            HStack(spacing: 6) {
                DifficultyBars(difficulty: difficulty)
                Text(difficulty.rawValue)
                    .font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.thinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.primary.opacity(0.08), lineWidth: 1))
            // A little more to tap than there is to see.
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityLabel("Difficulty")
        .accessibilityValue(difficulty.rawValue)
        .accessibilityIdentifier("difficultyButton")
        .popover(isPresented: $isOpen) {
            levels
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .presentationCompactAdaptation(.popover)
                // Solid, or a flag behind it makes the small print unreadable.
                .presentationBackground(Color(.secondarySystemGroupedBackground))
        }
    }

    private var levels: some View {
        VStack(spacing: 0) {
            ForEach(Difficulty.allCases) { level in
                if level != Difficulty.allCases.first {
                    // A full point: a hairline divider can vanish between two rows.
                    Color(.separator).frame(height: 1).padding(.leading, 48)
                }
                Button {
                    isOpen = false
                    difficulty = level
                } label: {
                    HStack(spacing: 14) {
                        DifficultyBars(difficulty: level)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.rawValue)
                                .font(.body.weight(.semibold))
                            Text(caption(level))
                                .font(.footnote)
                                .foregroundStyle(Color.quietText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.tint)
                            .opacity(level == difficulty ? 1 : 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(level == difficulty ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
        .frame(width: 300)
    }
}

/// One, two or three filled bars.
private struct DifficultyBars: View {
    let difficulty: Difficulty

    var body: some View {
        let filled = (Difficulty.allCases.firstIndex(of: difficulty) ?? 0) + 1
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<Difficulty.allCases.count, id: \.self) { bar in
                Capsule()
                    .fill(bar < filled ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.2)))
                    .frame(width: 3.5, height: 6 + 3.5 * CGFloat(bar))
            }
        }
    }
}

#Preview {
    GameHeader(title: "Question 1", subtitle: "Which country is this?", score: 0,
               difficulty: .constant(.normal), caption: \.caption)
        .padding()
}
