import Foundation

/// How loud the pre-alarm sound is at a moment (AUD-01, D-13, D-14). The value is the player's own volume,
/// which the system scales by the device volume, so Birdi never touches the system volume (D-15).
public enum AudioLevel {
    /// How long the sound takes to fade out from the alarm time on, in seconds (D-14).
    public static let fadeOutSeconds = 1.0
    /// How long playback that starts inside the window takes to reach the curve's level, in seconds.
    public static let softStartSeconds = 3.0
    /// A device volume below this is "at or near zero" (D-15).
    public static let lowVolumeThreshold: Float = 0.05

    /// 0 before the window. Inside it, `maxVolume` on the sunrise's eased curve, so light and sound rise
    /// together. From the alarm time, a linear fade to 0 over `fadeOutSeconds`, then 0.
    ///
    /// Playback that started after the window start (a late entry, a resume after a call) rises to the curve
    /// over `softStartSeconds` instead of jumping. The fade starts from the level reached at the alarm time,
    /// so a start just before it never gets louder while fading. A `maxVolume` outside 0...1 is clamped.
    public static func volume(at now: Date, window: WakeWindow, maxVolume: Float, playbackStartedAt: Date?) -> Float {
        guard now >= window.start, maxVolume.isFinite else { return 0 }
        let peak = Double(min(max(maxVolume, 0), 1))

        func softStart(at moment: Date) -> Double {
            guard let playbackStartedAt, playbackStartedAt > window.start else { return 1 }
            return min(max(moment.timeIntervalSince(playbackStartedAt) / softStartSeconds, 0), 1)
        }

        guard now >= window.fireDate else {
            return Float(peak * SunriseCurve.eased(window.progress(at: now)) * softStart(at: now))
        }
        let left = max(1 - now.timeIntervalSince(window.fireDate) / fadeOutSeconds, 0)
        return Float(peak * softStart(at: window.fireDate) * left)
    }
}

/// The kinds of output an audio route can name, without AVFoundation.
public enum AudioPortKind: Equatable, Sendable {
    case builtInSpeaker
    case builtInReceiver
    case wiredHeadphones
    case bluetooth
    case airPlay
    case carAudio
    case other
}

/// Where the pre-alarm sound has to go (AUD-02, D-15).
public enum AudioRoutePolicy {
    /// True unless wired headphones are among the outputs, so the sound never vanishes into Bluetooth earbuds
    /// that are idle in their case.
    public static func shouldOverrideToSpeaker(outputs: [AudioPortKind]) -> Bool {
        !outputs.contains(.wiredHeadphones)
    }
}

/// Whether the pre-alarm sound may come back after an interruption (AUD-03, D-16).
public enum AudioResumePolicy {
    /// True only before the alarm time: from then on AlarmKit's tone has the room to itself.
    public static func shouldResume(now: Date, fireDate: Date) -> Bool {
        now < fireDate
    }
}
