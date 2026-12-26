import BirdiCore
import SwiftUI

/// The objects Photo Hunt may pick from (D-10): the fixed catalog, with at least one always chosen.
struct PhotoObjectList: View {
    @Binding var draft: AlarmDraft

    var body: some View {
        let chosen = PhotoObjectCatalog.migrated(draft.heavySleeper.photoTargetObjects)
        List {
            Section {
                ForEach(PhotoObjectCatalog.all) { object in
                    let isChosen = chosen.contains(object.id)
                    Button {
                        draft.heavySleeper.photoTargetObjects = Self.toggled(object.id, in: chosen)
                    } label: {
                        HStack {
                            Text(object.name)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            if isChosen {
                                Image(systemName: "checkmark")
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                    .accessibilityHint(isChosen && chosen.count == 1 ? ChallengeText.keepOneHint : "")
                }
            } footer: {
                Text(ChallengeText.objectsFooter)
            }
        }
        .navigationTitle(ChallengeText.objectsTitle)
    }

    /// Adds or removes `id`, keeping catalog order. The last chosen object stays.
    static func toggled(_ id: String, in ids: [String]) -> [String] {
        let current = PhotoObjectCatalog.migrated(ids)
        var chosen = Set(current)
        if chosen.contains(id) {
            guard chosen.count > 1 else { return current }
            chosen.remove(id)
        } else {
            chosen.insert(id)
        }
        return PhotoObjectCatalog.all.map(\.id).filter(chosen.contains)
    }
}
