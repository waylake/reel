import Testing
import SwiftUI
@testable import Reel

@Suite("링크별 다운로드 범위")
@MainActor
struct ImportTests {
    private let video = "https://www.youtube.com/watch?v=aaaa&t=3"
    private let mixed = "https://www.youtube.com/watch?v=aaaa&list=PL1&index=7&t=3"
    private let channel = "https://youtube.com/@예시/shorts?si=xyz"

    private func store() -> QueueStore {
        let settings = AppSettings()
        settings.defaultPlaylistMode = .single
        settings.maxPlaylistItems = 2
        return QueueStore(settings: settings, live: false)
    }

    private func page(_ ids: [String]) -> MediaMetadata.PlaylistInfo {
        .init(isPlaylist: ids.count > 1, count: ids.count, entries: ids.map {
            .init(url: "https://youtu.be/\($0)", title: "영상 \($0)", durationSeconds: 90)
        }, channelName: "테스트")
    }

    @Test func distinguishesLists() {
        #expect(MediaLink("https://youtube.com/watch?v=a&blacklist=123")?.kind == .single)
        #expect(MediaLink("https://youtu.be/a?list=")?.kind == .single)
        #expect(MediaLink("https://music.youtube.com/watch?v=a&list=RD123")?.hasChoice == true)
        #expect(MediaLink("https://youtu.be/a?list=PL123")?.videoURL == "https://youtu.be/a")
        #expect(MediaLink("https://youtube.com/playlist?list=PL123")?.videoURL == nil)
        #expect(MediaLink("https://youtube.com/c/Example")?.kind == .channel)
        #expect(MediaLink("https://youtube.com/live/abc?list=PL")?.hasChoice == true)
    }

    @Test func ordinaryPasteAndDuplicate() {
        let s = store()
        s.settings.defaultPlaylistMode = .all
        s.receive([video])
        s.receive(["https://youtu.be/aaaa?si=A"])
        #expect(s.tasks.count == 1)
        #expect(s.tasks.first?.options.playlistMode == .single)
        #expect(s.notice != nil)
        #expect(s.drafts.isEmpty)
        s.receive([])
        #expect(s.notice != nil)
    }

    @Test func mixedVideoDoesNotExpandOnConfirm() throws {
        let s = store()
        s.receive([mixed])
        let d = try #require(s.drafts.first)
        #expect(s.tasks.isEmpty)
        #expect(d.single)
        d.preset = .audioM4A
        d.destination = URL(fileURLWithPath: "/tmp")
        s.finish(d, confirm: true)
        s.finish(d, confirm: true)
        #expect(s.tasks.map(\.url) == [video])
        #expect(s.tasks.first?.options.preset == .audioM4A)
        #expect(s.tasks.first?.options.outputDirectory.path == "/tmp")
        #expect(s.tasks.first?.options.playlistMode == .single)
    }

    @Test func playlistLimitAndSelection() throws {
        let s = store()
        s.settings.defaultPlaylistMode = .all
        s.receive([mixed])
        let d = try #require(s.drafts.first)
        #expect(!d.single)
        #expect(s.tasks.isEmpty)
        d.append(page(["one","two","three"]), size: 2)
        #expect(d.selected.count == 2 && d.truncated && !d.more)
        d.query = "one"
        d.setSelected(d.visible, false)
        s.finish(d, confirm: true)
        #expect(s.tasks.map(\.title) == ["영상 two"])
    }

    @Test func channelAndSearch() throws {
        let s = store()
        s.receive([channel])
        let d = try #require(s.drafts.first)
        #expect(d.collectionURL.hasSuffix("/shorts"))
        #expect(!d.single)
        d.changeTab("videos")
        #expect(d.collectionURL.hasSuffix("/videos"))
        d.append(page(["one","two","three"]), size: 2)
        #expect(d.selected.isEmpty && d.more)
        s.finish(d, confirm: true)
        #expect(s.drafts.count == 1 && s.tasks.isEmpty)
        d.query = "two"
        d.setSelected(d.visible, true)
        d.append(page(["three","two"]), size: 2)
        #expect(d.selected.count == 1 && d.entries.count == 3)
        d.setSelected(d.entries, true)
        s.finish(d, confirm: true)
        #expect(s.tasks.reversed().map(\.title) == ["영상 one","영상 two","영상 three"])
    }

    @Test func selectionSurvivesTabChanges() throws {
        let s = store()
        s.receive([channel])
        let d = try #require(s.drafts.first)
        d.append(page(["short"]), size: 2)
        d.setSelected(d.entries, true)
        d.changeTab("videos")
        d.append(page(["long"]), size: 2)
        d.setSelected(d.entries, true)
        #expect(d.otherCount == 1)
        d.changeTab("shorts")
        #expect(d.entries.map(\.title) == ["영상 short"])
        #expect(d.chosen.count == 2)
        s.finish(d, confirm: true)
        #expect(s.tasks.count == 2)
    }

    @Test func clipboardAndBatches() throws {
        let s = store()
        let raw = "\(video) https://vimeo.com/1,\(channel)\n\(video)"
        let urls = ClipboardMonitor.extractMediaURLs(from: raw)
        #expect(urls == [video, "https://vimeo.com/1", channel])
        s.receive(urls)
        #expect(s.drafts.count == 2)
        let first = try #require(s.drafts.first)
        #expect(first.isBatch && first.selected.count == 2)
        s.finish(first, confirm: true)
        let second = try #require(s.drafts.first)
        s.finish(second, confirm: false)
        #expect(s.drafts.isEmpty && s.tasks.count == 2)
    }

    @Test func oneEntryAndMalformedRows() throws {
        let data = Data("""
        @@RP@@{"url":"https://youtu.be/a","title":"제목 | A","playlist_title":"내 목록","duration":120}
        @@RP@@{"url":"file:///tmp/test","title":"파일"}
        @@RP@@{"url":"https://youtube.com/@other","title":"채널"}
        """.utf8)
        let info = try #require(MediaMetadata.playlistInfo(from: data))
        #expect(info.entries.count == 1)
        #expect(info.playlistTitle == "내 목록")
        let s = store()
        s.receive(["https://youtube.com/playlist?list=PL"])
        let d = try #require(s.drafts.first)
        d.append(info, size: 2)
        s.finish(d, confirm: true)
        #expect(s.tasks.first?.title == "제목 | A")
    }

    @Test func previewAndCancel() throws {
        let s = store()
        s.receive([video], review: true)
        let d = try #require(s.drafts.first)
        #expect(d.single && s.tasks.isEmpty)
        s.finish(d, confirm: false)
        #expect(s.tasks.isEmpty && s.drafts.isEmpty)
    }

    @Test func minimumSize() {
        let s = store()
        s.receive(["https://example.org/first", "https://example.org/second"])
        for _ in 0...1 {
            let view = MainWindowView().environment(s).environment(s.settings)
                .frame(width: 720, height: 480)
            let host = NSHostingController(rootView: view)
            host.view.frame = NSRect(x: 0, y: 0, width: 720, height: 480)
            host.view.layoutSubtreeIfNeeded()
            #expect(host.view.fittingSize.width == 720)
            if let d = s.drafts.first { s.finish(d, confirm: true) }
        }
    }
}
