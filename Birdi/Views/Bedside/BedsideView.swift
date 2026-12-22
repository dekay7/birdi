import BirdiCore
import SwiftUI

/// The Bedside Mode screen (BED-01): pure black for an OLED panel with one very dim red clock, hours and
/// minutes only, and nothing else. A tap peeks: the clock brightens with the alarm time and the exit hint
/// under it for about 5 seconds (D-06). A swipe up leaves, and so does the VoiceOver action "Exit Bedside Mode".
///
/// Once a minute the clock moves to a new spot within 8 points of the center so a night of the same digits
/// does not burn into the panel (BED-04, D-05).
///
/// The session is passed in so later plans (sunrise, I'm Up) read its state without changing the cover. It is
/// a night surface, so it ignores Light and Dark appearance.
struct BedsideView: View {
    let session: BedsideSession
    let onExit: () -> Void

    /// The idle clock color, `#4A0905`: about 1.3:1 against black on purpose, so the room stays dark (D-05).
    static let idleClockColor = Color(red: 0x4A / 255, green: 0x09 / 255, blue: 0x05 / 255)

    /// The clock and peek line color while peeking, `#A31D14` (about 2.6:1 on black, D-06).
    static let peekColor = Color(red: 0xA3 / 255, green: 0x1D / 255, blue: 0x14 / 255)

    /// Space between the clock and the first peek line, in points (UI-SPEC 2xl).
    static let peekLineGap: CGFloat = 48

    /// The swipe that exits must travel at least this far up, in points (D-06).
    static let exitSwipeDistance: CGFloat = 40

    /// Content fades in from black, never pops (UI-SPEC: 0.6 second ease-out).
    @State private var isShown = false

    /// With Reduce Motion on, the clock does not slide to its new spot: it crossfades instead (UI-SPEC).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black
            TimelineView(.everyMinute) { context in
                driftingClock(at: context.date)
            }
            .opacity(isShown ? 1 : 0)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { session.peek() }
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

    // MARK: Clock and peek lines

    /// Peeks fade in over 0.3 s and out over 1 s (UI-SPEC motion summary).
    private var peekAnimation: Animation {
        .easeInOut(duration: session.isPeeking ? 0.3 : 1)
    }

    /// The clock at this minute's drift offset. The peek lines are part of it, so they move together.
    ///
    /// A normal move slides over 2 seconds. With Reduce Motion the view gets a new identity each minute, so the
    /// old clock fades out and the new one fades in at its new spot over 0.5 seconds.
    private func driftingClock(at date: Date) -> some View {
        let minute = ClockDrift.minuteIndex(for: date)
        let drift = ClockDrift.offset(forMinute: minute)
        return ZStack {
            clock(at: date)
                .offset(x: drift.x, y: drift.y)
                .id(reduceMotion ? minute : 0)
                .transition(.opacity)
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.5) : .easeInOut(duration: 2), value: minute)
    }

    private func clock(at date: Date) -> some View {
        let calendar = session.services?.scheduler.calendar() ?? .autoupdatingCurrent
        return Text(date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
            .font(.system(size: 96, weight: .regular, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(session.isPeeking ? Self.peekColor : Self.idleClockColor)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .padding(.horizontal, 24)
            .accessibilityLabel(
                BedsideText.clockAccessibilityLabel(time: date, calendar: calendar, locale: .autoupdatingCurrent)
            )
            .accessibilityAction(named: BedsideText.exitActionName) { onExit() }
            // The peek lines hang below the clock without moving it, so the clock stays centered.
            .overlay(alignment: .bottom) {
                peekLines(calendar: calendar)
                    .alignmentGuide(.bottom) { $0[.top] - Self.peekLineGap }
            }
            .animation(peekAnimation, value: session.isPeeking)
    }

    /// "Alarm at 6:30 AM" and "Swipe up to exit", visible only while peeking.
    private func peekLines(calendar: Calendar) -> some View {
        VStack(spacing: 8) {
            Text(BedsideText.alarmAt(session.fireDate, calendar: calendar, locale: .autoupdatingCurrent))
                .font(.system(size: 22, weight: .regular))
            Text(BedsideText.exitHint)
                .font(.system(size: 17, weight: .regular))
        }
        .foregroundStyle(Self.peekColor)
        .fixedSize()
        .opacity(session.isPeeking ? 1 : 0)
        .accessibilityHidden(!session.isPeeking)
    }
}
