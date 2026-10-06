import Foundation

/// A subtitle or audio track the viewer can pick. The live engine builds these from the
/// `AVMediaSelectionGroup`s of the asset; previews and tests create them directly.
public struct MediaTrack: Identifiable, Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case subtitle
        case audio
    }

    public var id: String
    public var kind: Kind
    /// The name shown in the menu, such as "English" or "Español".
    public var displayName: String
    /// A BCP 47 language code such as `en` or `pt-BR`, when known.
    public var languageCode: String?
    /// A short note after the name, such as "SDH", "5.1" or "Audio Description".
    public var detail: String?

    public init(id: String, kind: Kind, displayName: String, languageCode: String? = nil, detail: String? = nil) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.languageCode = languageCode
        self.detail = detail
    }

    /// The name with the detail, for example "English (SDH)".
    public var fullName: String {
        guard let detail, !detail.isEmpty else { return displayName }
        return "\(displayName) (\(detail))"
    }
}

/// The subtitle and audio tracks of the current item and which ones are selected.
///
/// Subtitles can be off (`selectedSubtitleID == nil`); audio always has a selection when there
/// are audio tracks.
public struct TrackSelection: Hashable, Sendable {
    public var subtitles: [MediaTrack]
    public var audio: [MediaTrack]
    public var selectedSubtitleID: MediaTrack.ID?
    public var selectedAudioID: MediaTrack.ID?

    public init(
        subtitles: [MediaTrack] = [],
        audio: [MediaTrack] = [],
        selectedSubtitleID: MediaTrack.ID? = nil,
        selectedAudioID: MediaTrack.ID? = nil
    ) {
        self.subtitles = subtitles
        self.audio = audio
        self.selectedSubtitleID = subtitles.contains { $0.id == selectedSubtitleID } ? selectedSubtitleID : nil
        self.selectedAudioID = audio.contains { $0.id == selectedAudioID } ? selectedAudioID : audio.first?.id
    }

    /// No tracks at all: the subtitles and audio button is hidden.
    public var isEmpty: Bool { subtitles.isEmpty && audio.count < 2 }

    public var selectedSubtitle: MediaTrack? {
        subtitles.first { $0.id == selectedSubtitleID }
    }

    public var selectedAudio: MediaTrack? {
        audio.first { $0.id == selectedAudioID }
    }

    /// "Off" or the selected subtitle's full name.
    public var subtitleSummary: String {
        selectedSubtitle?.fullName ?? "Off"
    }

    /// Selects a subtitle track, or turns subtitles off with `nil`.
    /// - Returns: `false` when no subtitle track has that ID; the selection is unchanged then.
    @discardableResult
    public mutating func selectSubtitle(_ id: MediaTrack.ID?) -> Bool {
        guard let id else {
            selectedSubtitleID = nil
            return true
        }
        guard subtitles.contains(where: { $0.id == id }) else { return false }
        selectedSubtitleID = id
        return true
    }

    /// Selects an audio track.
    /// - Returns: `false` when no audio track has that ID; the selection is unchanged then.
    @discardableResult
    public mutating func selectAudio(_ id: MediaTrack.ID) -> Bool {
        guard audio.contains(where: { $0.id == id }) else { return false }
        selectedAudioID = id
        return true
    }

    /// The first track whose language matches one of `preferredLanguages` in order, comparing
    /// the language part only ("en-GB" matches "en"). Tracks with a detail (SDH, commentary)
    /// lose against a plain track of the same language.
    public static func preferredTrack(in tracks: [MediaTrack], preferredLanguages: [String]) -> MediaTrack? {
        for language in preferredLanguages {
            let wanted = baseLanguage(language)
            let matches = tracks.filter { track in
                guard let code = track.languageCode else { return false }
                return baseLanguage(code) == wanted
            }
            if let plain = matches.first(where: { $0.detail == nil }) ?? matches.first {
                return plain
            }
        }
        return nil
    }

    static func baseLanguage(_ code: String) -> String {
        let separators: Set<Character> = ["-", "_"]
        return String(code.prefix { !separators.contains($0) }).lowercased()
    }
}
