import Foundation

/// yt-dlp --dump-single-json 에서 UI에 필요한 필드만 추린 값.
struct MediaMetadata: Sendable {
    var title: String
    var durationSeconds: Double?
    var thumbnailURL: URL?
    var width: Int?
    var height: Int?
    var vcodec: String?
    var approxBytes: Double?
    var uploader: String?

    /// 플레이리스트 항목 1개 (flat-playlist 결과의 entry).
    struct PlaylistEntry: Sendable, Identifiable {
        let url: String
        let title: String
        let durationSeconds: Double?
        let id: String

        init(url: String, title: String, durationSeconds: Double?) {
            self.url = url
            self.title = title
            self.durationSeconds = durationSeconds
            self.id = MediaLink(url)?.identity ?? url
        }
    }

    /// `--flat-playlist --print` 결과 해석 — 단일 영상인지 플레이리스트/채널인지, 항목 목록.
    /// 새 출력은 JSON 한 줄씩, 예전 파이프 구분 출력도 읽는다.
    struct PlaylistInfo: Sendable {
        var isPlaylist: Bool
        var count: Int?              // 항목 수
        var entries: [PlaylistEntry]
        var playlistTitle: String? = nil
        var channelName: String?      // 채널/업로더 표시명 (없을 수 있음)
    }

    // MARK: - 단일 영상 메타데이터 (--no-playlist)

    private struct DTO: Decodable {
        let title: String?
        let duration: Double?
        let thumbnail: String?
        let width: Int?
        let height: Int?
        let vcodec: String?
        let filesize_approx: Double?
        let uploader: String?
    }

    init?(jsonData: Data) {
        if let dto = try? JSONDecoder().decode(DTO.self, from: jsonData) {
            self.init(dto: dto)
            return
        }
        // 여러 줄로 나올 경우 첫 JSON 객체만 시도
        if let first = String(data: jsonData, encoding: .utf8)?
            .split(whereSeparator: \.isNewline)
            .first(where: { $0.hasPrefix("{") }),
           let d = String(first).data(using: .utf8),
           let dto = try? JSONDecoder().decode(DTO.self, from: d) {
            self.init(dto: dto)
            return
        }
        return nil
    }

    private init(dto: DTO) {
        title = dto.title ?? "제목 없음"
        durationSeconds = dto.duration
        thumbnailURL = dto.thumbnail.flatMap { URL(string: $0) }
        width = dto.width
        height = dto.height
        vcodec = (dto.vcodec == "none") ? nil : dto.vcodec
        approxBytes = dto.filesize_approx
        uploader = dto.uploader
    }

    // MARK: - 플레이리스트 정보 (--flat-playlist --print)

    /// `--flat-playlist --print` 줄 출력에서 항목 목록과 채널명을 뽑는다.
    /// 큰 채널(수백 항목)에서 `--dump-single-json`이 JSON을 잘려 개수가 틀렸던 문제를
    /// 줄 기반 파싱으로 해결한다. 항목이 2개 이상이면 플레이리스트/채널로 본다.
    static func playlistInfo(from data: Data) -> PlaylistInfo? {
        guard let text = String(data: data, encoding: .utf8) else { return nil }
        let s = ArgumentBuilder.sentinel

        var entries: [PlaylistEntry] = []
        var playlistTitle: String? = nil
        var channelName: String? = nil

        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            guard line.hasPrefix(s) else { continue }
            if line.hasPrefix(s + "{") {
                guard let fields = try? JSONSerialization.jsonObject(with: Data(line.dropFirst(s.count).utf8)) as? [String: Any],
                      let url = fields["webpage_url"] as? String ?? fields["url"] as? String,
                      let link = MediaLink(url), let single = link.videoURL else { continue }
                if playlistTitle == nil { playlistTitle = fields["playlist_title"] as? String }
                if channelName == nil { channelName = fields["uploader"] as? String }
                entries.append(PlaylistEntry(url: single, title: fields["title"] as? String ?? single,
                                             durationSeconds: fields["duration"] as? Double))
                continue
            }
            // s | id | url | duration | uploader | title...
            let parts = line.components(separatedBy: "|")
            guard parts.count >= 6, parts[0] == s else { continue }

            guard let url = MediaLink(parts[2])?.videoURL else { continue }

            let duration = Double(parts[3]).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }

            if channelName == nil, parts[4] != "NA", !parts[4].isEmpty { channelName = parts[4] }

            let title = parts[5...].joined(separator: "|")
            entries.append(PlaylistEntry(url: url, title: title.isEmpty ? url : title, durationSeconds: duration))
        }

        // 항목 2개 이상이면 플레이리스트/채널 (단일 영상은 flat-playlist로 1줄만 출력).
        let isPlaylist = entries.count >= 2
        return PlaylistInfo(isPlaylist: isPlaylist, count: entries.count, entries: entries, playlistTitle: playlistTitle, channelName: channelName)
    }
}
