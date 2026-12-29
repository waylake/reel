import SwiftUI

struct MainWindowView: View {
    @Environment(QueueStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var dropTargeted = false
    @State private var clearing = false
    var paste: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            if let message = store.notice {
                HStack {
                    Label(message, systemImage: "info.circle")
                    Spacer()
                    QuickIconButton(symbol: "xmark", help: "닫기") { store.notice = nil }
                }
                .padding(.horizontal, 20).padding(.vertical, 6)
                .background(Theme.fieldFill)
            }
            if let draft = store.drafts.first {
                ImportView(draft: draft).id(draft.id)
            } else if store.tasks.isEmpty {
                WelcomeView(paste: paste, targeted: dropTargeted)
            } else {
                LibraryView()
            }
        }
        .frame(minWidth: 720, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        .background {
            if opaque { Color(nsColor: .windowBackgroundColor).ignoresSafeArea() }
            else { VisualEffectBackground().ignoresSafeArea() }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if store.drafts.isEmpty {
                    if !store.tasks.isEmpty {
                        Button("링크 붙여넣기", systemImage: "plus") { paste() }
                            .help("링크 붙여넣기 (⌘V)")
                    }
                    Menu {
                        Picker("기본 포맷", selection: Binding(get: { settings.defaultPreset }, set: {
                            settings.defaultPreset = $0
                            settings.persist()
                        })) {
                            ForEach(Preset.allCases) { p in Label(p.title, systemImage: p.symbol).tag(p) }
                        }
                    } label: {
                        Label(settings.defaultPreset.shortTitle, systemImage: settings.defaultPreset.symbol)
                    }
                    .help("기본 포맷 변경 · \(settings.defaultPreset.title)")
                    Button("저장 폴더 열기", systemImage: "folder") {
                        NSWorkspace.shared.open(settings.outputDirectory)
                    }.help(settings.outputDirectoryPath)
                    if store.completedCount > 0 {
                        Button("완료 기록 지우기", systemImage: "trash") { clearing = true }
                            .help("완료 기록만 지우기")
                    }
                }
                SettingsLink { Label("설정", systemImage: "gearshape") }.help("설정 (⌘,)")
            }
        }
        .confirmationDialog("완료 기록 \(store.completedCount)개를 지울까요?", isPresented: $clearing) {
            Button("기록 지우기", role: .destructive) { store.clearCompleted() }
        } message: { Text("저장한 파일은 그대로 남습니다.") }
        .dropDestination(for: URL.self) { urls, _ in
            let links = urls.flatMap { url -> [String] in
                if url.isFileURL, url.pathExtension.lowercased() == "txt",
                   let text = try? String(contentsOf: url, encoding: .utf8) {
                    return ClipboardMonitor.extractMediaURLs(from: text)
                }
                return ClipboardMonitor.extractMediaURL(from: url.absoluteString).map { [$0] } ?? []
            }
            store.receive(links)
            return !links.isEmpty
        } isTargeted: { dropTargeted = $0 }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .background(Theme.accent.opacity(0.07)).padding(8).allowsHitTesting(false)
            }
        }
    }
}

private struct LibraryView: View {
    enum Filter: String, CaseIterable {
        case all = "전체", active = "진행 중", done = "완료", issues = "실패·취소"

        func matches(_ state: DownloadState) -> Bool {
            switch self {
            case .all: true
            case .active: state.isActive || state == .queued || state == .paused
            case .done: state == .completed
            case .issues: state == .failed || state == .cancelled
            }
        }
    }

    @Environment(QueueStore.self) private var store
    @AppStorage("reel.library.grid") private var grid = false
    @State private var filter = Filter.all
    @State private var search = ""


    var body: some View {
        let filtered = store.tasks.filter {
            filter.matches($0.state) && (search.isEmpty || $0.title.localizedStandardContains(search)
                                        || $0.url.localizedStandardContains(search))
        }
        let current = filtered.filter { Filter.active.matches($0.state) }
        let history = filtered.filter { !Filter.active.matches($0.state) }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text("다운로드").font(.system(size: 24, weight: .bold))
                Text("\(store.tasks.count)").font(.title2.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                SearchBox(text: $search, prompt: "제목 또는 링크 검색")
                    .frame(maxWidth: 232)
                Picker("보기", selection: $grid) {
                    Image(systemName: "list.bullet").tag(false).accessibilityLabel("목록")
                    Image(systemName: "square.grid.2x2").tag(true).accessibilityLabel("격자")
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            .padding(.bottom, 16)
            HStack {
                Picker("필터", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { item in
                        Text(item.rawValue + "  \(store.tasks.filter { item.matches($0.state) }.count)").tag(item)
                    }
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
                Spacer()
                if store.activeCount > 0 {
                    Text("\(store.activeCount)개 받는 중").foregroundStyle(.secondary)
                    ProgressView(value: store.overallProgress).tint(Theme.accent).frame(width: 78)
                }
            }.padding(.bottom, 16)
            Divider()
            if filtered.isEmpty {
                ContentUnavailableView {
                    Label(search.isEmpty ? "해당하는 항목이 없습니다" : "검색 결과가 없습니다", systemImage: "magnifyingglass")
                } actions: {
                    Button("전체 보기") { filter = .all; search = "" }
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if !current.isEmpty {
                                section("진행 중", tasks: current.reversed())
                            }
                            if !history.isEmpty {
                                section("기록", tasks: history)
                            }
                        }.padding(.vertical, 16)
                    }
                    .onChange(of: store.revealID) { _, id in
                        if let id { DispatchQueue.main.async { proxy.scrollTo(id, anchor: .top) } }
                    }
                }
            }
        }
        .padding(.horizontal, 24).padding(.top, 14)
        .onChange(of: store.revealID) { _, _ in filter = .all; search = "" }
    }

    @ViewBuilder private func section(_ name: String, tasks: [DownloadTask]) -> some View {
        if filter == .all {
            Text(name).font(.headline).foregroundStyle(.secondary)
        }
        if grid {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 205, maximum: 325), spacing: 16)], spacing: 16) {
                ForEach(tasks) { task in DownloadCardView(task: task) }
            }
        } else {
            ForEach(tasks) { task in DownloadCardView(task: task, row: true) }
        }
    }
}

struct SearchBox: View {
    @Binding var text: String
    var prompt: String
    @FocusState private var focused: Bool
    @State private var editing = false
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            if editing {
                TextField(prompt, text: $text)
                    .textFieldStyle(.plain).focused($focused)
                    .onAppear { focused = true }
                    .onChange(of: focused) { _, value in if !value { editing = false } }
                    .onSubmit { focused = false }
                    .onExitCommand { text = ""; focused = false }
            } else {
                Button { editing = true } label: {
                    Text(text.isEmpty ? prompt : text)
                        .lineLimit(1).foregroundStyle(text.isEmpty ? Color.secondary : Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut("f").help("검색 (⌘F)")
            }
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 10).frame(height: 30)
        .background(Theme.fieldFill, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.hairlineColor, lineWidth: 1))
    }
}
