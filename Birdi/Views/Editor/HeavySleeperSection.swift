import BirdiCore
import SwiftUI

/// The editor's Heavy Sleeper section (HS-01).
struct HeavySleeperSection: View {
    enum Row: Hashable {
        case toggle, challenge, state, count, movingTarget, phrase, phraseLine, objects, advanced
    }

    @Binding var draft: AlarmDraft

    var body: some View { EmptyView() }

    static func rows(for config: HeavySleeperConfig) -> [Row] { [] }

    static func countBinding(_ draft: Binding<AlarmDraft>) -> Binding<Int> { .constant(0) }
}
