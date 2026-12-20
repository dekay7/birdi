import BirdiCore
import SwiftUI

/// The full-screen "Are you up?" prompt (CHK-02). It only shows the words it is given and calls the two
/// closures it is given; the rule that decides whether it exists lives in BirdiCore. Alarms Home passes the
/// coordinator's two answers, and Settings, Diagnostics, Previews and tests passes closures that only record a
/// preview result, so the preview is this exact layout.
///
/// There is no mascot art here: the mascot belongs to the empty state and the briefing only.
struct WakeUpPromptView: View {
    let text: WakeUpPromptText
    let onImUp: () -> Void
    let onNotYet: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "alarm")
                    .font(.system(size: 64))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                    .padding(.top, 32)

                Text(text.title)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 8) {
                    Text(text.detail)
                        .font(.title3)
                    Text(text.followUpLine)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    Button {
                        onImUp()
                    } label: {
                        Text(WakeUpPromptText.confirmTitle)
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityLabel("I'm up. Cancels the follow-up alarm.")

                    Button {
                        onNotYet()
                    } label: {
                        Text(WakeUpPromptText.declineTitle)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Not yet. Closes this and keeps the follow-up alarm.")
                }
                .padding(.top, 8)
            }
            .padding(24)
        }
    }
}

/// Presents the prompt as one full-screen cover over the app root. It also tells the coordinator when the
/// scene becomes active (a cold launch included, because `initial: true` runs once when the view appears).
private struct WakeUpPromptCover: ViewModifier {
    let prompts: WakeUpPromptCoordinator
    @Environment(\.scenePhase) private var scenePhase
    /// Drives the cover. It is switched on after the view exists, so the cover is never asked to present at
    /// first render.
    @State private var isShowing = false
    /// The last prompt, kept while the cover animates out so it does not flash empty.
    @State private var lastPrompt: WakeUpPrompt?

    func body(content: Content) -> some View {
        let presentable = prompts.isPresentable
        let currentPrompt = prompts.current
        return content
            .onChange(of: scenePhase, initial: true) { _, phase in
                prompts.handleScenePhase(phase)
            }
            .onChange(of: currentPrompt, initial: true) { _, prompt in
                if let prompt { lastPrompt = prompt }
            }
            .onChange(of: presentable, initial: true) { _, value in
                isShowing = value
            }
            .onChange(of: isShowing) { _, showing in
                // A dismissal the system made while a prompt is still due counts as "Not yet", never as "I'm up".
                if !showing, prompts.isPresentable {
                    prompts.notYet()
                }
            }
            .fullScreenCover(isPresented: $isShowing) {
                if let prompt = lastPrompt ?? currentPrompt {
                    WakeUpPromptView(
                        text: prompt.text,
                        onImUp: { Task { await prompts.confirmCurrent() } },
                        onNotYet: { prompts.notYet() }
                    )
                }
            }
    }
}

extension View {
    /// One "Are you up?" cover above everything under this view, including the Home sheets.
    func wakeUpPromptCover(_ prompts: WakeUpPromptCoordinator) -> some View {
        modifier(WakeUpPromptCover(prompts: prompts))
    }
}
