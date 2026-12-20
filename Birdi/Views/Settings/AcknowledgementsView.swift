import BirdiCore
import SwiftUI

/// Settings, About (SET-03). A single row today; it is its own screen so later About content has a place.
struct AboutView: View {
    var body: some View {
        Form {
            NavigationLink("Acknowledgements") {
                AcknowledgementsView()
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Credits for every tone and loop in `sounds.json` (SET-03, D-21). The list is built from the manifest
/// when the screen opens, so the sounds that ship are the sounds that are credited.
struct AcknowledgementsView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        let sections = SoundCredits.sections(from: services.catalog)
        Group {
            if sections.isEmpty {
                ContentUnavailableView(
                    SoundCredits.emptyTitle,
                    systemImage: "music.note.list",
                    description: Text(SoundCredits.emptyMessage)
                )
            } else {
                List {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.credits) { credit in
                                CreditRow(credit: credit)
                            }
                        } header: {
                            Text(section.title)
                        } footer: {
                            // The footer sits under the last section only.
                            if section.id == sections.last?.id {
                                Text(SoundCredits.footer)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CreditRow: View {
    let credit: SoundCredit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(credit.title)
                .font(.body.weight(.semibold))
            Text("By \(credit.author)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(credit.licenseName)
                .font(.footnote)
                .foregroundStyle(.secondary)
            sourceView
        }
    }

    @ViewBuilder
    private var sourceView: some View {
        switch credit.source {
        case .link(let url):
            Link(url.absoluteString, destination: url)
                .font(.footnote)
                .lineLimit(2)
                .truncationMode(.middle)
        case .text(let text):
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
