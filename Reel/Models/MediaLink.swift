import Foundation

enum MediaLinkKind: Sendable {
    case single, playlist, channel, other
}

/// 원본은 목록 조회에, videoURL은 현재 영상 하나를 받을 때만 쓴다.
struct MediaLink: Sendable {
    let raw: String
    let host: String
    let kind: MediaLinkKind
    let videoID: String?
    let videoURL: String?
    let displayName: String

    var hasChoice: Bool { kind == .playlist && videoURL != nil }
    var isCollection: Bool { kind == .playlist || kind == .channel }
    var identity: String { videoID.map { "youtube:\($0)" } ?? raw }
    var poster: URL? {
        videoID.flatMap { URL(string: "https://i.ytimg.com/vi/\($0)/mqdefault.jpg") }
    }

    init?(_ rawText: String) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.contains(where: \.isWhitespace),
              var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = components.host?.lowercased(), !host.isEmpty,
              components.url != nil else { return nil }

        self.raw = text
        self.host = host
        let path = components.path.split(separator: "/").map(String.init)
        let first = path.first?.lowercased() ?? ""
        let items = components.queryItems ?? []
        let list = items.first { $0.name == "list" && $0.value?.isEmpty == false }?.value
        let short = host == "youtu.be" || host.hasSuffix(".youtu.be")
        let youtube = host == "youtube.com" || host.hasSuffix(".youtube.com")
            || host == "youtube-nocookie.com" || host.hasSuffix(".youtube-nocookie.com")
        let channel = youtube && (first.hasPrefix("@") || ["channel","user","c"].contains(first) && path.count > 1)
        var id: String?
        if short { id = path.first }
        if youtube && first == "watch" { id = items.first { $0.name == "v" }?.value }
        if youtube && ["shorts","embed","live","v"].contains(first) && path.count > 1 && path[1] != "videoseries" {
            id = path[1]
        }
        if let candidate = id, candidate.isEmpty || candidate.contains(where: {
            !$0.isASCII || !($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
        }) { id = nil }
        videoID = id

        if channel {
            kind = .channel
            displayName = first.hasPrefix("@") ? path[0] : path[1]
        } else if list != nil || first == "playlist" || (!youtube && path.contains("playlist")) {
            kind = .playlist
            displayName = list ?? host
        } else {
            kind = id == nil ? .other : .single
            displayName = id.map { "YouTube · \($0)" } ?? host
        }
        if kind == .playlist, id != nil {
            let remainder = items.filter { !["list", "index", "start_radio", "playnext"].contains($0.name) }
            components.queryItems = remainder.isEmpty ? nil : remainder
            videoURL = components.string
        } else {
            videoURL = kind == .channel || kind == .playlist ? nil : text
        }
    }
}
