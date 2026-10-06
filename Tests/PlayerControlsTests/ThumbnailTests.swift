import CoreGraphics
import Foundation
import Testing
@testable import PlayerControls

@Suite("Thumbnails")
struct ThumbnailTests {
    @Test("Times map to the thumbnail interval")
    func keys() {
        let timeline = ThumbnailTimeline(interval: 10)
        #expect(timeline.key(for: 0) == 0)
        #expect(timeline.key(for: 9.99) == 0)
        #expect(timeline.key(for: 10) == 10)
        #expect(timeline.key(for: 1_427) == 1_420)
        #expect(timeline.key(for: -4) == 0)
    }

    @Test("The end of the video uses the last full interval")
    func endKey() {
        let timeline = ThumbnailTimeline(interval: 10)
        #expect(timeline.key(for: 3_134, duration: 3_134) == 3_130)
        #expect(timeline.key(for: 5_000, duration: 3_134) == 3_130)
        #expect(timeline.key(for: 60, duration: 60) == 50)
    }

    @Test("All thumbnail times of a video")
    func times() {
        let timeline = ThumbnailTimeline(interval: 10)
        #expect(timeline.times(duration: 35) == [0, 10, 20, 30])
        #expect(timeline.times(duration: 30) == [0, 10, 20])
        #expect(timeline.times(duration: 0).isEmpty)
    }

    @Test("The preview provider draws an image of the requested size")
    func previewProvider() async throws {
        let provider = PreviewThumbnailProvider(duration: 3_134, pixelSize: CGSize(width: 160, height: 90))
        let thumbnail = try #require(await provider.thumbnail(at: 1_427))
        #expect(thumbnail.time == 1_420)
        #expect(thumbnail.image.width == 160)
        #expect(thumbnail.image.height == 90)
    }

    @Test("Different moments get different pictures")
    func previewVaries() throws {
        let size = CGSize(width: 32, height: 18)
        let start = try #require(PreviewThumbnailProvider.renderLandscape(progress: 0, size: size))
        let middle = try #require(PreviewThumbnailProvider.renderLandscape(progress: 0.5, size: size))
        let startData: Data = try #require(start.dataProvider?.data) as Data
        let middleData: Data = try #require(middle.dataProvider?.data) as Data
        #expect(startData != middleData)
    }
}
