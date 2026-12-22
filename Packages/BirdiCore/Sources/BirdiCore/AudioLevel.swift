import Foundation

/// How loud the pre-alarm sound is at a moment (AUD-01, D-13, D-14).
public enum AudioLevel {
    /// How long the sound takes to fade out from the alarm time on, in seconds (D-14).
    public static let fadeOutSeconds = 1.0
    /// How long playback that starts inside the window takes to reach the curve's level, in seconds.
    public static let softStartSeconds = 3.0
    /// A device volume below this is "at or near zero" (D-15).
    public static let lowVolumeThreshold: Float = 0.05

    public static func volume(at now: Date, window: WakeWindow, maxVolume: Float, playbackStartedAt: Date?) -> Float {
        0
    }
}
