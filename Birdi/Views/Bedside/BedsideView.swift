import BirdiCore
import SwiftUI

/// The Bedside Mode screen (BED-01): pure black for an OLED panel with one very dim red clock, hours and
/// minutes only, and nothing else. A tap peeks: the clock brightens with the alarm time and the exit hint
/// under it for about 5 seconds (D-06). A swipe up leaves, and so does the VoiceOver action "Exit Bedside Mode".
///
/// Once a minute the clock moves to a new spot within 8 points of the center so a night of the same digits
/// does not burn into the panel (BED-04, D-05).
///
/// Inside the I'm Up window the I'm Up button stays hidden. A tap reveals it, low contrast on a dark scrim,
/// and a second tap on the labeled button turns the alarm off and leaves Bedside Mode (D-03).
///
/// The session is passed in so later plans (the sunrise wash) read its state without changing the cover. It is
/// a night surface, so it ignores Light and Dark appearance.
struct BedsideView: View {
    let session: BedsideSession
    let onExit: () -> Void

    /// The idle clock color, `#4A0905`: about 1.3:1 against black on purpose, so the room stays dark (D-05).
    static let idleClockColor = Color(red: 0x4A / 255, green: 0x09 / 255, blue: 0x05 / 255)

    /// The clock and peek line color while peeking, `#A31D14` (about 2.6:1 on black, D-06).
    static let peekColor = Color(red: 0xA3 / 255, green: 0x1D / 255, blue: 0x14 / 255)

    /// The cream of the revealed controls, `#FFD1A8` (UI-SPEC accent, reserved for the I'm Up reveal).
    static let controlColor = Color(red: 0xFF / 255, green: 0xD1 / 255, blue: 0xA8 / 255)

    /// Space between the clock and the first peek line, in points (UI-SPEC 2xl).
    static let peekLineGap: CGFloat = 48

    /// Space between the I'm Up button and the bottom safe area, in points (UI-SPEC 3xl).
    static let imUpBottomMargin: CGFloat = 64

    /// The swipe that exits must travel at least this far up, in points (D-06).
    static let exitSwipeDistance: CGFloat = 40

    /// Content fades in from black, never pops (UI-SPEC: 0.6 second ease-out).
    @State private var isShown = false

    /// With Reduce Motion on, the clock does not slide to its new spot: it crossfades instead (UI-SPEC).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ZStack {
                Color.black
                sunriseWash
                TimelineView(.everyMinute) { context in
                    driftingClock(at: context.date)
                }
                .opacity(isShown ? 1 : 0)
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { handleTap() }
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

            // Inside the safe area, so the button sits 64 points above the bottom edge of the usable screen.
            VStack {
                Spacer()
                TimelineView(.everyMinute) { _ in
                    imUpButton
                }
                .padding(.bottom, Self.imUpBottomMargin)
            }
            .opacity(isShown ? 1 : 0)
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { isShown = true }
        }
    }

    /// Inside the I'm Up window a tap reveals the I'm Up button, otherwise it peeks at the clock. Whether the
    /// window is open is judged at the moment of the tap, against the scheduler's clock.
    private func handleTap() {
        if session.isImUpAvailable {
            session.revealImUp()
        } else {
            session.peek()
        }
    }

    // MARK: Sunrise wash

    /// One flat color over the black, no horizon and no gradient (D-01). Its color and strength come from the
    /// session's frame, which the one second tick refreshes. A one second linear animation joins the ticks, so
    /// the screen warms continuously instead of stepping.
    private var sunriseWash: some View {
        let frame = session.frame
        return Color(
            red: (frame?.color.red ?? 0) / 255,
            green: (frame?.color.green ?? 0) / 255,
            blue: (frame?.color.blue ?? 0) / 255
        )
        .opacity(isShown ? (frame?.washOpacity ?? 0) : 0)
        .animation(.linear(duration: 1), value: frame)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Clock and peek lines

    /// Peeks and reveals fade in over 0.3 s and out over 1 s (UI-SPEC motion summary).
    private var peekAnimation: Animation {
        .easeInOut(duration: session.isPeeking || session.isImUpRevealed ? 0.3 : 1)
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
        let showsImUpAction = session.isImUpAvailable
        return Text(date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
            .font(.system(size: 96, weight: .regular, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(session.isPeeking ? Self.peekColor : Self.idleClockColor)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .padding(.horizontal, 24)
            // The clock fades out as the sunrise begins (D-04). Only the digits fade: the peek and reveal lines
            // hang in the overlay below and must stay readable on the wash.
            .opacity(session.clockOpacity)
            .animation(.linear(duration: 1), value: session.clockOpacity)
            .accessibilityLabel(
                BedsideText.clockAccessibilityLabel(time: date, calendar: calendar, locale: .autoupdatingCurrent)
            )
            .accessibilityActions {
                Button(BedsideText.exitActionName) { onExit() }
                // Offered only while the window is open, the same moment a tap would reveal the button.
                if showsImUpAction {
                    Button(BedsideText.showImUpActionName) { session.revealImUp() }
                }
            }
            // The peek lines hang below the clock without moving it, so the clock stays centered.
            .overlay(alignment: .bottom) {
                peekLines(calendar: calendar)
                    .alignmentGuide(.bottom) { $0[.top] - Self.peekLineGap }
            }
            .animation(peekAnimation, value: session.isPeeking)
    }

    /// "Alarm at 6:30 AM" and "Swipe up to exit". While peeking they show in the peek red. While the I'm Up
    /// button is revealed they show in cream on a black 60 percent scrim (UI-SPEC), so they can be read over
    /// the sunrise wash.
    private func peekLines(calendar: Calendar) -> some View {
        let revealed = session.isImUpRevealed
        return VStack(spacing: 8) {
            Text(BedsideText.alarmAt(session.fireDate, calendar: calendar, locale: .autoupdatingCurrent))
                .font(.system(size: 22, weight: .regular))
            Text(BedsideText.exitHint)
                .font(.system(size: 17, weight: .regular))
        }
        .foregroundStyle(revealed ? Self.controlColor : Self.peekColor)
        .padding(revealed ? 16 : 0)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(revealed ? 0.6 : 0))
        )
        .fixedSize()
        .opacity(session.isPeeking || revealed ? 1 : 0)
        .animation(peekAnimation, value: session.isImUpRevealed)
        .accessibilityHidden(!(session.isPeeking || revealed))
    }

    // MARK: I'm Up

    /// The I'm Up capsule: 56 points tall, at least 240 wide, a black 45 percent fill, the label in cream at
    /// the session's control opacity. Invisible and untouchable until a tap reveals it, so a half-asleep tap on
    /// the screen cannot reach it (T-02-10). It stays in the accessibility tree while the window is open, so
    /// VoiceOver can use it without the visual reveal.
    private var imUpButton: some View {
        let revealed = session.isImUpRevealed
        return Button {
            Task { await session.imUp() }
        } label: {
            Text(BedsideText.imUpTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Self.controlColor.opacity(session.controlOpacity))
                .padding(.horizontal, 24)
                .frame(minWidth: 240, minHeight: 56)
                .background(Capsule().fill(Color.black.opacity(0.45)))
        }
        .buttonStyle(.plain)
        .opacity(revealed ? 1 : 0)
        .allowsHitTesting(revealed)
        .animation(peekAnimation, value: session.isImUpRevealed)
        .accessibilityHidden(!(revealed || session.isImUpAvailable))
    }
}
