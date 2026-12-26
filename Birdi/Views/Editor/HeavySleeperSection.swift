import BirdiCore
import SwiftUI

/// The editor's Heavy Sleeper section (HS-01, D-10, D-11): the toggle, the challenge and its settings. Like the
/// other sections it edits the draft only, so nothing reaches the scheduler until Save. Switching the type keeps
/// the values of the other types.
struct HeavySleeperSection: View {
    /// The rows of the section, in the order of 03-UI-SPEC section 1.
    enum Row: Hashable {
        case toggle, challenge, state, count, movingTarget, phrase, phraseLine, objects, advanced
    }

    @Binding var draft: AlarmDraft

    var body: some View {
        Section {
            ForEach(Self.rows(for: draft.heavySleeper), id: \.self) { row in
                view(for: row)
            }
        } header: {
            Text(ChallengeText.editorTitle)
        } footer: {
            Text(draft.heavySleeper.isEnabled ? ChallengeText.editorFooterOn : ChallengeText.editorFooterOff)
        }
    }

    static func rows(for config: HeavySleeperConfig) -> [Row] {
        guard config.isEnabled else { return [.toggle] }
        switch config.challengeType {
        case .shake: return [.toggle, .challenge, .count]
        case .tap: return [.toggle, .challenge, .state, .count, .movingTarget]
        case .mantra: return [.toggle, .challenge, .phrase, .phraseLine, .state, .count]
        case .photoHunt: return [.toggle, .challenge, .objects, .state, .count, .advanced]
        }
    }

    /// Shows a stored count that is not an option as the nearest one, and changes the draft only when the user
    /// picks.
    static func countBinding(_ draft: Binding<AlarmDraft>) -> Binding<Int> {
        Binding(
            get: { HeavySleeperConfig.nearestCount(draft.wrappedValue.heavySleeper.targetCount) },
            set: { draft.wrappedValue.heavySleeper.targetCount = $0 }
        )
    }

    @ViewBuilder
    private func view(for row: Row) -> some View {
        switch row {
        case .toggle:
            Toggle(ChallengeText.editorTitle, isOn: $draft.heavySleeper.isEnabled)
        case .challenge:
            Picker(ChallengeText.typePickerTitle, selection: $draft.heavySleeper.challengeType) {
                Text(ChallengeText.shakeTypeName).tag(ChallengeType.shake)
                Text(ChallengeText.tapTypeName).tag(ChallengeType.tap)
                Text(ChallengeText.mantraTypeName).tag(ChallengeType.mantra)
                Text(ChallengeText.photoHuntTypeName).tag(ChallengeType.photoHunt)
            }
        case .count:
            countRow
        case .movingTarget:
            Toggle(ChallengeText.movingTargetTitle, isOn: $draft.heavySleeper.movingTapTarget)
        case .state, .phrase, .phraseLine, .objects, .advanced:
            EmptyView()
        }
    }

    private var countRow: some View {
        let type = draft.heavySleeper.challengeType
        let title =
            switch type {
            case .shake: ChallengeText.shakeCountTitle
            case .tap: ChallengeText.tapCountTitle
            case .mantra, .photoHunt: ChallengeText.fallbackCountTitle
            }
        return VStack(alignment: .leading, spacing: 4) {
            Picker(title, selection: Self.countBinding($draft)) {
                ForEach(HeavySleeperConfig.countOptions, id: \.self) { count in
                    Text("\(count)").tag(count)
                }
            }
            if type == .mantra || type == .photoHunt {
                Text(ChallengeText.fallbackCountLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
