import BirdiCore
import SwiftUI

/// The objects Photo Hunt may pick from (D-10).
struct PhotoObjectList: View {
    @Binding var draft: AlarmDraft

    var body: some View { EmptyView() }

    static func toggled(_ id: String, in ids: [String]) -> [String] { ids }
}
