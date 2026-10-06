import Foundation
import Testing
@testable import PlayerControls

@Suite("Subtitle and audio tracks")
struct TrackSelectionTests {
    let english = MediaTrack(id: "en", kind: .subtitle, displayName: "English", languageCode: "en")
    let englishSDH = MediaTrack(id: "en-sdh", kind: .subtitle, displayName: "English", languageCode: "en", detail: "SDH")
    let spanish = MediaTrack(id: "es", kind: .subtitle, displayName: "Español", languageCode: "es-419")
    let stereo = MediaTrack(id: "a-en", kind: .audio, displayName: "English", languageCode: "en")
    let dub = MediaTrack(id: "a-es", kind: .audio, displayName: "Español", languageCode: "es")

    @Test("Unknown selections are dropped and audio defaults to the first track")
    func initialSelection() {
        let selection = TrackSelection(subtitles: [english], audio: [stereo, dub], selectedSubtitleID: "fr", selectedAudioID: "nope")
        #expect(selection.selectedSubtitleID == nil)
        #expect(selection.selectedAudioID == "a-en")
        #expect(selection.subtitleSummary == "Off")
    }

    @Test("Selecting subtitles, turning them off and rejecting unknown IDs")
    func subtitles() {
        var selection = TrackSelection(subtitles: [english, englishSDH], audio: [stereo])
        let selected = selection.selectSubtitle("en-sdh")
        #expect(selected)
        #expect(selection.selectedSubtitle == englishSDH)
        #expect(selection.subtitleSummary == "English (SDH)")
        let unknown = selection.selectSubtitle("de")
        #expect(!unknown)
        #expect(selection.selectedSubtitleID == "en-sdh")
        let off = selection.selectSubtitle(nil)
        #expect(off)
        #expect(selection.selectedSubtitle == nil)
    }

    @Test("Selecting audio")
    func audio() {
        var selection = TrackSelection(audio: [stereo, dub])
        let selected = selection.selectAudio("a-es")
        #expect(selected)
        #expect(selection.selectedAudio == dub)
        let unknown = selection.selectAudio("a-fr")
        #expect(!unknown)
        #expect(selection.selectedAudioID == "a-es")
    }

    @Test("No subtitles and a single audio track count as empty")
    func empty() {
        #expect(TrackSelection().isEmpty)
        #expect(TrackSelection(audio: [stereo]).isEmpty)
        #expect(!TrackSelection(audio: [stereo, dub]).isEmpty)
        #expect(!TrackSelection(subtitles: [english]).isEmpty)
    }

    @Test("Preferred languages pick plain tracks first and match regions loosely")
    func preferred() {
        let tracks = [englishSDH, english, spanish]
        #expect(TrackSelection.preferredTrack(in: tracks, preferredLanguages: ["en-GB"]) == english)
        #expect(TrackSelection.preferredTrack(in: tracks, preferredLanguages: ["fr", "es"]) == spanish)
        #expect(TrackSelection.preferredTrack(in: tracks, preferredLanguages: ["de"]) == nil)
        #expect(TrackSelection.preferredTrack(in: [englishSDH], preferredLanguages: ["en"]) == englishSDH)
    }

    @Test("Full names include the detail")
    func fullName() {
        #expect(english.fullName == "English")
        #expect(englishSDH.fullName == "English (SDH)")
    }
}
