import BirdiCore
import SwiftUI

/// The full-screen view a ringing Birdi alarm opens (ACT-04, D-10, D-11). It shows the alarm's label and
/// time, then Slide to Wake. It only shows the words it is given and calls the one closure it is given, so
/// Previews and tests can show this exact layout without ringing anything.
///
/// Birdi never silences or replaces AlarmKit's own ring; this view sits on top of it. It is a sunrise
/// surface, so it ignores Light and Dark appearance.
struct ActiveAlarmView: View {
    let label: String
    let fireDate: Date
    let onSlideToWake: () -> Void

    /// The 5500K end of the sunrise, `#FFEDDE`, so the handoff from Bedside Mode has no color jump.
    static let background = Color(red: 0xFF / 255, green: 0xED / 255, blue: 0xDE / 255)
    /// Text and track ink, `#2B1A12` (about 15:1 on the background).
    static let ink = Color(red: 0x2B / 255, green: 0x1A / 255, blue: 0x12 / 255)
    /// The Slide to Wake knob, sunrise orange `#D9560B`, the only accent on this screen.
    static let knobColor = Color(red: 0xD9 / 255, green: 0x56 / 255, blue: 0x0B / 255)

    /// The widest the content gets, in points, so iPad landscape stays readable.
    static let maxContentWidth: CGFloat = 480

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        let parts = ActiveAlarmText.timeParts(fireDate, calendar: calendar, locale: locale)
        ZStack {
            Self.background.ignoresSafeArea()

            // The ScrollView keeps Slide to Wake reachable at large text sizes and on iPad landscape.
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        // The label and the time read as one heading, so VoiceOver says them together.
                        VStack(spacing: 8) {
                            Text(ActiveAlarmText.label(label))
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(Self.ink)
                                .multilineTextAlignment(.center)
                                .lineLimit(3)
                                .truncationMode(.tail)

                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(parts.time)
                                    .font(.system(size: 96, weight: .semibold, design: .rounded))
                                    .minimumScaleFactor(0.5)
                                    .lineLimit(1)
                                if let dayPeriod = parts.dayPeriod {
                                    Text(dayPeriod)
                                        .font(.title2.weight(.semibold))
                                }
                            }
                            .foregroundStyle(Self.ink)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 64)

                        Color.clear.frame(height: 32)

                        // The challenge slot (D-11). It renders nothing and takes no height in Phase 2.
                        // Phase 3 inserts the Heavy Sleeper challenges here, before Slide to Wake.
                        EmptyView()

                        Spacer(minLength: 32)

                        SlideToWake(onComplete: onSlideToWake)
                            .padding(.bottom, 48)
                    }
                    .padding(.horizontal, 24)
                    .frame(maxWidth: Self.maxContentWidth)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
    }
}
