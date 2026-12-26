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
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var model: HeavySleeperEditorModel?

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

    /// Under the phrase: the warning instead of the hint while it is too short to check.
    static func phraseLine(for phrase: String) -> String {
        HeavySleeperConfig.wordCount(phrase) < HeavySleeperConfig.minPhraseWords
            ? ChallengeText.phraseTooShort : ChallengeText.phraseLine
    }

    static func limited(_ phrase: String) -> String {
        String(phrase.prefix(HeavySleeperConfig.maxPhraseLength))
    }

    @ViewBuilder
    private func view(for row: Row) -> some View {
        switch row {
        case .toggle:
            Toggle(ChallengeText.editorTitle, isOn: $draft.heavySleeper.isEnabled)
                .task {
                    guard model == nil else { return }
                    let created = HeavySleeperEditorModel(environment: services.challengeEnvironment)
                    model = created
                    await created.opened(with: draft.heavySleeper)
                }
                .onChange(of: draft.heavySleeper.isEnabled) { _, isOn in
                    // Turning it on picks the challenge that is already selected.
                    if isOn { choose(draft.heavySleeper.challengeType) }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await model?.becameActive(draft.heavySleeper) }
                }
        case .challenge:
            Picker(ChallengeText.typePickerTitle, selection: $draft.heavySleeper.challengeType) {
                Text(ChallengeText.shakeTypeName).tag(ChallengeType.shake)
                Text(ChallengeText.tapTypeName).tag(ChallengeType.tap)
                Text(ChallengeText.mantraTypeName).tag(ChallengeType.mantra)
                Text(ChallengeText.photoHuntTypeName).tag(ChallengeType.photoHunt)
            }
            .onChange(of: draft.heavySleeper.challengeType) { _, type in
                choose(type)
            }
        case .count:
            countRow
        case .movingTarget:
            Toggle(ChallengeText.movingTargetTitle, isOn: $draft.heavySleeper.movingTapTarget)
        case .state:
            if let notice = model?.notice {
                stateRow(notice)
            }
        case .phrase:
            TextField(ChallengeText.phraseTitle, text: phrase, prompt: Text(HeavySleeperConfig.defaultPhrase), axis: .vertical)
                .lineLimit(1...3)
        case .phraseLine:
            Text(Self.phraseLine(for: draft.heavySleeper.mantraPhrase))
                .font(.footnote)
                .foregroundStyle(.secondary)
        case .objects:
            NavigationLink {
                PhotoObjectList(draft: $draft)
            } label: {
                LabeledContent(
                    ChallengeText.objectsTitle,
                    value: ChallengeText.chosenCount(
                        PhotoObjectCatalog.migrated(draft.heavySleeper.photoTargetObjects).count))
            }
        case .advanced:
            DisclosureGroup(ChallengeText.advancedTitle) {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(ChallengeText.pickerToggleTitle, isOn: $draft.heavySleeper.usePrivacyPhotoPicker)
                        .onChange(of: draft.heavySleeper.usePrivacyPhotoPicker) { _, usesPicker in
                            Task { await model?.photoPickerChanged(to: usesPicker, draft: $draft) }
                        }
                    Text(ChallengeText.pickerToggleLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var phrase: Binding<String> {
        Binding(
            get: { draft.heavySleeper.mantraPhrase },
            set: { draft.heavySleeper.mantraPhrase = Self.limited($0) }
        )
    }

    private func choose(_ type: ChallengeType) {
        Task { await model?.typeChanged(to: type, draft: $draft) }
    }

    // MARK: Permission and speech states

    @ViewBuilder
    private func stateRow(_ notice: HeavySleeperEditorModel.Notice) -> some View {
        switch notice {
        case .microphoneDenied:
            stateLabel("mic.slash", ChallengeText.microphoneOffMessage)
            settingsButton
        case .cameraDenied:
            stateLabel("camera", ChallengeText.cameraOffMessage)
            settingsButton
            Button(ChallengeText.usePickerTitle) { model?.usePhotoPicker(draft: $draft) }
        case .microphoneOffLater:
            stateLabel("mic.slash", ChallengeText.savedMantraAccessOff)
            settingsButton
        case .cameraOffLater:
            stateLabel("camera", ChallengeText.savedPhotoAccessOff)
            settingsButton
        case .speechDownloading(let fraction):
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: fraction) {
                    Text(ChallengeText.speechProgress(fraction))
                }
                Text(ChallengeText.speechDownloadLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        case .speechFailed:
            stateLabel("exclamationmark.triangle", ChallengeText.speechDownloadFailed)
            Button(ChallengeText.speechRetryTitle) {
                let phrase = draft.heavySleeper.normalized().mantraPhrase
                Task { await model?.retryDownload(phrase: phrase) }
            }
        case .speechReady:
            stateLabel("checkmark.circle", ChallengeText.speechReady)
        case .mantraUnsupportedDevice:
            stateLabel("mic.slash", ChallengeText.mantraUnsupportedDevice)
        case .mantraUnsupportedLanguage:
            stateLabel("mic.slash", ChallengeText.mantraUnsupportedLanguage)
        }
    }

    private func stateLabel(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
        }
    }

    /// The button and, under it, why to save first.
    private var settingsButton: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(ChallengeText.openSettingsTitle) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .buttonStyle(.borderless)
            Text(ChallengeText.saveFirstLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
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
