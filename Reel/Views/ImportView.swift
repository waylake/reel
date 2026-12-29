import SwiftUI

/// 한 번에 한 소스를 검토한다. 창 크기와 무관하게 확정 버튼은 항상 보인다.
struct ImportView: View {
    @Environment(QueueStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Bindable var draft: ImportDraft
    @State private var nextPage = false
    @State private var loadAll = false

    private var channel: Bool { draft.link.kind == .channel }
    private var count: Int { draft.single ? 1 : draft.selected.count }
    private var kind: String {
        if draft.isBatch { return "여러 링크" }
        if channel { return "채널" }
        if draft.link.hasChoice { return "재생목록에 포함된 영상" }
        return draft.single ? "영상" : "재생목록"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Label(kind, systemImage: channel ? "person.crop.circle" : draft.single ? "play.rectangle" : "rectangle.stack")
                    .font(.headline)
                if store.drafts.count > 1 {
                    Text("외 \(store.drafts.count - 1)건").foregroundStyle(.secondary)
                }
                Spacer()
                if draft.link.hasChoice {
                    Picker("받을 범위", selection: Binding(get: { draft.single }, set: {
                        draft.single = $0
                        reload()
                    })) {
                        Text("이 영상만").tag(true)
                        Text("목록에서 선택").tag(false)
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 260)
                } else if channel {
                    Picker("채널 탭", selection: Binding(get: { draft.channelTab }, set: {
                        nextPage = false
                        loadAll = false
                        draft.changeTab($0)
                    })) {
                        Text("동영상").tag("videos")
                        Text("Shorts").tag("shorts")
                        Text("라이브").tag("streams")
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 248)
                }
            }
            .padding(.vertical, 14).padding(.horizontal, 24)
            Divider()
            if draft.single {
                singlePreview
            } else {
                HStack(spacing: 0) {
                    summary
                    Divider()
                    collection
                }
            }
            Divider()
            footer
        }
        .task(id: draft.request) {
            await draft.load(using: store.engine, browser: settings.cookiesFromBrowser, nextPage: nextPage, all: loadAll)
        }
    }

    private func reload(more: Bool = false, all: Bool = false) {
        loadAll = all
        nextPage = more
        draft.request = UUID()
    }

    private var singlePreview: some View {
        GeometryReader { geometry in
            let width = min(500, geometry.size.width * 0.49, geometry.size.height * 1.42)
            HStack(spacing: 30) {
                Thumbnail(url: draft.metadata?.thumbnailURL ?? draft.link.poster,
                          width: width, height: width * 9 / 16, duration: Fmt.duration(draft.metadata?.durationSeconds))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.16), radius: 12, y: 6)
                VStack(alignment: .leading, spacing: 12) {
                    Text(draft.metadata?.uploader ?? draft.link.host).foregroundStyle(.secondary).lineLimit(1)
                    Text(draft.metadata?.title ?? draft.link.displayName)
                        .font(.system(size: 22, weight: .bold)).lineLimit(3)
                        .help(draft.link.raw)
                    if draft.loading {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text("영상 정보 확인 중…").foregroundStyle(.secondary)
                        }
                    } else if draft.failure != nil {
                        Text("미리보기를 불러오지 못했습니다. 링크로 바로 받을 수 있습니다.")
                            .foregroundStyle(.secondary).help(draft.failure ?? "")
                        Button("다시 시도") { reload() }
                    } else if let meta = draft.metadata {
                        Text(Fmt.resolutionLabel(width: meta.width, height: meta.height, vcodec: meta.vcodec))
                            .foregroundStyle(.secondary)
                    }
                    if draft.link.hasChoice {
                        Label("재생목록의 다른 영상은 받지 않습니다.", systemImage: "checkmark.circle")
                            .foregroundStyle(.secondary).font(.callout)
                    }
                }.frame(maxWidth: 340, alignment: .leading)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 32)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !draft.isBatch {
                Thumbnail(url: draft.entries.first.flatMap { MediaLink($0.url)?.poster },
                          width: 200, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Text(draft.title).font(.title3.bold()).lineLimit(3).help(draft.title)
            if !draft.isBatch {
                Text(channel ? draft.link.displayName : draft.uploader ?? draft.link.host).font(.callout).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).help(draft.link.raw)
            }
            Spacer(minLength: 4)
            Text("\(count)개 선택").font(.system(size: 22, weight: .bold)).monospacedDigit()
            let chosen = draft.chosen
            if !chosen.isEmpty && chosen.allSatisfy({ ($0.durationSeconds ?? 0) > 0 }) {
                Label(Fmt.duration(chosen.compactMap(\.durationSeconds).reduce(0, +)), systemImage: "clock")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            if channel && draft.otherCount > 0 {
                Text("다른 탭에서 선택한 \(draft.otherCount)개 포함").font(.caption)
            }
            if count > 0 {
                Button("전체 선택 해제") { draft.selected.removeAll() }.buttonStyle(.link)
            }
        }
        .frame(width: 200, alignment: .leading)
        .padding(22).frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.fieldFill)
    }

    @ViewBuilder private var collection: some View {
        if draft.entries.isEmpty {
            if let failure = draft.failure {
                ContentUnavailableView {
                    Label("영상을 불러오지 못했습니다", systemImage: "exclamationmark.circle")
                } description: {
                    Text(failure).lineLimit(4).textSelection(.enabled)
                } actions: {
                    Button("다시 시도") { reload() }
                }.padding()
            } else {
                ProgressView("목록을 불러오는 중…").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            let rows = draft.visible
            let all = !rows.isEmpty && rows.allSatisfy { draft.selected.contains($0.id) }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    SearchBox(text: $draft.query, prompt: "\(draft.entries.count)개에서 검색")
                    Button(all ? (draft.query.isEmpty ? "선택 해제" : "결과 선택 해제") : draft.query.isEmpty ? "모두 선택" : "결과 선택") {
                        draft.setSelected(rows, !all)
                    }.disabled(rows.isEmpty)
                    if rows.count > 10 {
                        Button(channel ? "최신 10개" : "처음 10개") {
                            draft.setSelected(draft.entries, false)
                            draft.setSelected(Array(rows.prefix(10)), true)
                        }.help("현재 선택을 검색 결과의 첫 10개로 바꿉니다.")
                    }
                }.padding(.horizontal, 16).padding(.vertical, 12)
                Divider()
                ScrollView {
                    LazyVStack(spacing: 2) {
                        if rows.isEmpty {
                            Text("검색 결과가 없습니다.").foregroundStyle(.secondary).padding(20)
                        }
                        ForEach(rows) { entry in
                            ImportRow(entry: entry, checked: draft.selected.contains(entry.id)) {
                                draft.setSelected([entry], !draft.selected.contains(entry.id))
                            }
                        }
                    }.padding(8)
                }.id(draft.query)
                if draft.more || draft.truncated {
                    Divider()
                    HStack {
                        if draft.loading {
                            ProgressView().controlSize(.small)
                            Text("목록을 불러오는 중…")
                        } else if let failure = draft.failure {
                            Button("이어 불러오기 재시도") { reload(more: true) }.help(failure)
                        } else if draft.more {
                            Text("\(draft.entries.count)개 표시").foregroundStyle(.secondary)
                            Spacer()
                            Button("더 불러오기") { reload(more: true) }
                            Button(channel ? "전체 불러오기" : "한도까지 불러오기") {
                                reload(more: true, all: true)
                            }
                        } else {
                            Text("설정한 한도에 따라 처음 \(draft.entries.count)개만 표시합니다.")
                                .foregroundStyle(.secondary)
                        }
                    }.font(.callout).padding(.horizontal, 18).frame(height: 40)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Picker("포맷", selection: $draft.preset) {
                ForEach(Preset.allCases) { preset in
                    Label(preset.title, systemImage: preset.symbol).tag(preset)
                }
            }.labelsHidden().fixedSize()
            Button(action: chooseFolder) {
                Label(draft.destination.lastPathComponent, systemImage: "folder")
                    .lineLimit(1).truncationMode(.middle).frame(maxWidth: 160, alignment: .leading)
            }.buttonStyle(.plain).help("저장 위치 변경 · \(draft.destination.path)")
            Spacer(minLength: 8)
            if store.drafts.count > 1 {
                Button("모두 취소") { store.drafts.removeAll() }.buttonStyle(.plain)
            }
            Button(store.drafts.count > 1 ? "건너뛰기" : "취소") { store.finish(draft, confirm: false) }
                .keyboardShortcut(.cancelAction)
            Button {
                store.finish(draft, confirm: true)
            } label: {
                Label(draft.single ? "이 영상 받기" : "\(count)개 받기", systemImage: "arrow.down")
            }
            .keyboardShortcut(.defaultAction).buttonStyle(ReelActionStyle()).disabled(count == 0)
        }
        .controlSize(.large).padding(.vertical, 16).padding(.horizontal, 20)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.directoryURL = draft.destination
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "선택"
        if panel.runModal() == .OK, let url = panel.url { draft.destination = url }
    }
}

private struct ImportRow: View {
    @Environment(\.colorScheme) private var scheme
    let entry: MediaMetadata.PlaylistEntry
    let checked: Bool
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(checked ? (scheme == .dark ? Color.mint : Theme.accent) : Color.secondary)
                Thumbnail(url: MediaLink(entry.url)?.poster, width: 88, height: 50,
                          duration: Fmt.duration(entry.durationSeconds))
                Text(entry.title).font(.system(size: 13, weight: .medium))
                    .lineLimit(2).truncationMode(.middle).help(entry.title)
                Spacer(minLength: 0)
            }
            .padding(8).contentShape(Rectangle())
            .background(checked ? Theme.accent.opacity(0.11) : hovering ? Theme.fieldFill : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .accessibilityLabel(entry.title).accessibilityValue(checked ? "선택됨" : "선택 안 됨")
    }
}
