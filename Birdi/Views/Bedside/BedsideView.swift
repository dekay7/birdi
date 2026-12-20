import BirdiCore
import SwiftUI

/// The Bedside Mode screen (BED-01): pure black for an OLED panel with one very dim red clock, hours and
/// minutes only, and nothing else. A swipe up leaves, and so does the VoiceOver action "Exit Bedside Mode".
///
/// The session is passed in now so later plans (clock peek, drift, sunrise) read its state without changing
/// the cover. It is a night surface, so it ignores Light and Dark appearance.
struct BedsideView: View {
    let session: BedsideSession
    let onExit: () -> Void

    /// The idle clock color, `#4A0905`: about 1.3:1 against black on purpose, so the room stays dark (D-05).
    static let idleClockColor = Color(red: 0x4A / 255, green: 0x09 / 255, blue: 0x05 / 255)

    /// The swipe that exits must travel at least this far up, in points (D-06).
    static let exitSwipeDistance: CGFloat = 40

    /// Content fades in from black, never pops (UI-SPEC: 0.6 second ease-out).
    @State private var isShown = false

    var body: some View {
        ZStack {
            Color.black
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 96, weight: .regular, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Self.idleClockColor)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.horizontal, 24)
                    .accessibilityLabel(
                        BedsideText.clockAccessibilityLabel(
                            time: context.date,
                            calendar: session.services?.scheduler.calendar() ?? .autoupdatingCurrent,
                            locale: .autoupdatingCurrent
                        )
                    )
                    .accessibilityAction(named: BedsideText.exitActionName) { onExit() }
            }
            .opacity(isShown ? 1 : 0)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: Self.exitSwipeDistance)
                .onEnded { value in
                    // Upward only: further up than the minimum, and more up than sideways.
                    let up = -value.translation.height
                    if up > Self.exitSwipeDistance, up > abs(value.translation.width) {
                        onExit()
                    }
                }
        )
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { isShown = true }
        }
    }
}
