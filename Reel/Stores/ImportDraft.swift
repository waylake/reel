import Foundation
import Observation

/// 확정 전의 선택은 큐 및 영속화에서 분리한다. 여러 번 붙여넣어도 앞의 선택이 유지된다.
@MainActor @Observable
final class ImportDraft: Identifiable {
    typealias Entry = MediaMetadata.PlaylistEntry
    let id = UUID()
    let link: MediaLink
    let isBatch: Bool
    let limit: Int?
    var preset: Preset
    var destination: URL
    var single: Bool
    var metadata: MediaMetadata?
    var entries: [Entry] = []
    var selected: Set<String> = []
    var query = ""
    var title: String
    var uploader: String?
    var loading = false
    var failure: String?
    var more = false
    var truncated = false
    var channelTab: String
    var request = UUID()
    private var offset = 0
    private struct Tab {
        var title: String
        var entries: [Entry]
        var offset: Int
        var more: Bool
    }
    private var cached: [String: Tab] = [:]

    var otherCount: Int {
        selected.subtracting(entries.map(\.id)).count
    }

    init(link: MediaLink, batch: [MediaLink] = [], settings: AppSettings) {
        self.link = link
        isBatch = !batch.isEmpty
        limit = link.kind == .playlist ? max(1, settings.maxPlaylistItems) : nil
        preset = settings.defaultPreset
        destination = settings.outputDirectory
        single = batch.isEmpty && (!link.isCollection || link.hasChoice && settings.defaultPlaylistMode == .single)
        title = batch.isEmpty ? link.displayName : "링크 \(batch.count)개"
        let tab = URL(string: link.raw)?.lastPathComponent ?? ""
        channelTab = ["shorts", "streams"].contains(tab) ? tab : "videos"
        if isBatch {
            var seen = Set<String>()
            entries = batch.compactMap {
                guard let url = $0.videoURL, seen.insert($0.identity).inserted else { return nil }
                return Entry(url: url, title: url, durationSeconds: nil)
            }
            title = "링크 \(entries.count)개"
            selected = Set(entries.map(\.id))
        }
    }

    var collectionURL: String {
        guard link.kind == .channel, var url = URLComponents(string: link.raw) else { return link.raw }
        let path = url.path.split(separator: "/")
        let root = path.prefix(path.first?.hasPrefix("@") == true ? 1 : 2)
        url.path = "/" + root.joined(separator: "/") + "/" + channelTab
        url.query = nil
        url.fragment = nil
        return url.string ?? link.raw
    }

    var visible: [Entry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty ? entries : entries.filter { $0.title.localizedStandardContains(term) }
    }

    var chosen: [Entry] {
        if single, let url = link.videoURL {
            return [Entry(url: url, title: metadata?.title ?? url, durationSeconds: metadata?.durationSeconds)]
        }
        let others = ["videos", "shorts", "streams"].compactMap { cached[$0]?.entries }.flatMap { $0 }
        var remaining = selected
        return (entries + others).filter { remaining.remove($0.id) != nil }
    }

    func changeTab(_ tab: String) {
        guard tab != channelTab else { return }
        cached[channelTab] = Tab(title: title, entries: entries, offset: offset, more: more)
        let restored = cached.removeValue(forKey: tab)
        channelTab = tab
        title = restored?.title ?? link.displayName
        query = ""
        offset = restored?.offset ?? 0
        entries = restored?.entries ?? []
        more = restored?.more ?? false
        truncated = false
        request = UUID()
    }

    func setSelected(_ items: [Entry], _ value: Bool) {
        if value { selected.formUnion(items.map(\.id)) }
        else { selected.subtract(items.map(\.id)) }
    }

    /// 1건을 더 읽어 다음 페이지 유무를 확인한다. 한 건짜리 목록도 유효하다.
    func append(_ page: MediaMetadata.PlaylistInfo, size: Int) {
        uploader = page.channelName ?? uploader
        if let name = page.playlistTitle ?? page.channelName, !name.isEmpty { title = name }
        let rows = page.entries.prefix(size)
        var seen = Set(entries.map(\.id))
        let new = rows.filter { seen.insert($0.id).inserted }
        if offset == 0 && link.kind == .playlist { setSelected(new, true) }
        entries += new
        offset += rows.count
        truncated = page.entries.count > size && limit.map { offset >= $0 } == true
        more = page.entries.count > size && !truncated
        if entries.isEmpty { failure = "표시할 영상이 없습니다. 링크와 공개 범위를 확인하세요." }
    }

    func load(using engine: DownloadEngine, browser: String?, nextPage: Bool = false, all: Bool = false) async {
        failure = nil
        guard !isBatch, single ? metadata == nil : (entries.isEmpty || nextPage) else {
            loading = false
            return
        }
        let token = request
        loading = true
        defer { if token == request { loading = false } }
        do {
            if single, let url = link.videoURL {
                let meta = try await engine.fetchMetadata(url: url)
                guard !Task.isCancelled, token == request else { return }
                metadata = meta
            } else {
                let size = min(all ? Int.max : 50, (limit ?? Int.max) - offset)
                guard size > 0 else { return }
                let range = all && limit == nil ? nil : (offset + 1)...(offset + size + 1)
                let page = try await engine.fetchPlaylistInfo(url: collectionURL, range: range, browser: browser)
                guard !Task.isCancelled, token == request else { return }
                append(page, size: size)
            }
        } catch {
            guard !Task.isCancelled, token == request else { return }
            failure = error.localizedDescription
        }
    }
}
