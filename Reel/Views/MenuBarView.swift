import SwiftUI

/// 진행 상황과 최근 결과를 바로 열 수 있는 메뉴바 팝오버.
struct MenuBarView: View {
    @Environment(QueueStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(ClipboardMonitor.self) private var clipboard
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var openWindow: () -> Void
    var accept: ([String]) -> Void

    private var engineMissing: Bool { BinaryResolver.ytdlp == nil }

    /// 스크롤 내용의 실제 높이. 팝오버는 ScrollView의 이상적 높이를 0으로 잡을 수 있어
    /// 측정값으로 높이를 정하고 최대 높이를 넘으면 스크롤한다.
    @State private var contentHeight: CGFloat = 0
    private let maxListHeight: CGFloat = 520

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(action: openWindow) {
                    Label("Reel", systemImage: "film.stack").font(.headline)
                }.buttonStyle(.plain)
                Spacer()
                if !store.drafts.isEmpty {
                    Button("선택 계속하기") { openWindow() }
                } else {
                    Button("링크 붙여넣기") { accept(ClipboardMonitor.pasteboardLinks()) }
                        .help("⌘V")
                }
            }.padding(14)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    if engineMissing {
                        SetupBanner()
                    }
                    if settings.autoDetectClipboard, let detected = clipboard.detectedURL {
                        clipboardBanner(detected)
                            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)),
                                                    removal: .opacity))
                    }
                    queueList
                }
                .padding(Theme.s3)
                .animation(Theme.motion(reduceMotion), value: clipboard.detectedURL)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .frame(height: min(max(contentHeight, 1), maxListHeight))

            Rectangle().fill(Theme.hairlineColor).frame(height: Theme.hairline)
            footer
        }
        .onAppear { if settings.autoDetectClipboard { clipboard.start() } }
        .onDisappear { clipboard.stop() }
        .onChange(of: settings.autoDetectClipboard) { _, enabled in
            if enabled { clipboard.start() } else { clipboard.stop() }
        }
    }

    // MARK: - 클립보드 배너 (일반 / 중복 분기)

    @ViewBuilder
    private func clipboardBanner(_ url: String) -> some View {
        let collection = MediaLink(url)?.isCollection == true
        let duplicate = collection ? nil : store.activeDuplicate(of: url)
        HStack(spacing: Theme.s3) {
            Image(systemName: duplicate == nil ? "doc.on.clipboard" : "checkmark.circle")
                .foregroundStyle(duplicate == nil ? Theme.accent : .green)
                .font(.system(size: 13))
            VStack(alignment: .leading, spacing: 2) {
                Text(duplicate == nil ? "복사된 링크 감지" : "이미 큐에 있는 링크")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(url)
                    .font(.system(size: 12))
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: Theme.s2)
            if duplicate == nil {
                Button(collection ? "선택…" : "받기") { accept([url]) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(Theme.accent)
            } else {
                Button("보기") { openWindow() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            QuickIconButton(symbol: "xmark", help: "이 링크 무시") {
                clipboard.dismiss()
            }
        }
        .padding(Theme.s3)
        .background(
            (duplicate == nil ? Theme.accent : Color.green).opacity(0.08),
            in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rField, style: .continuous)
                .strokeBorder((duplicate == nil ? Theme.accent : Color.green).opacity(0.18),
                              lineWidth: Theme.hairline)
        )
    }

    // MARK: - 카드 목록 (진행 중 + 최근 완료)

    /// 진행 중·대기·일시정지 항목. 실패·취소는 메인 윈도우에서 관리.
    private var activeTasks: [DownloadTask] {
        store.tasks.filter { $0.state.isActive || $0.state == .queued || $0.state == .paused }
    }

    /// 최근 완료 3개 — 팝오버를 열었을 때 방금 받은 것을 썸네일로 바로 확인.
    private var recentCompleted: [DownloadTask] {
        store.tasks
            .filter { $0.state == .completed }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
            .prefix(3)
            .map { $0 }
    }

    @ViewBuilder private var queueList: some View {
        let failed = store.tasks.filter { $0.state == .failed }
        if !failed.isEmpty {
            Button("다운로드 실패 \(failed.count)개 보기", action: openWindow)
                .foregroundStyle(.red)
        }
        if activeTasks.isEmpty && recentCompleted.isEmpty && failed.isEmpty {
            VStack(spacing: Theme.s2) {
                Image(systemName: "arrow.down.circle.dotted")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.tertiary)
                Text("링크를 복사한 뒤 ⌘V를 누르세요")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.s4 * 2)
        } else {
            VStack(alignment: .leading, spacing: Theme.s2) {
                ForEach(activeTasks.reversed().prefix(5)) { task in
                    DownloadCardView(task: task, row: true, compact: true)
                }
                if activeTasks.count > 5 {
                    Button("진행 중인 항목 \(activeTasks.count)개 모두 보기", action: openWindow)
                }
                if !recentCompleted.isEmpty {
                    Text("최근 받은 항목")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, activeTasks.isEmpty ? 0 : Theme.s2)
                        .padding(.leading, Theme.s1)
                    ForEach(recentCompleted) { task in
                        DownloadCardView(task: task, row: true, compact: true)
                    }
                }
            }
        }
    }

    // MARK: - 푸터

    private var footer: some View {
        HStack(spacing: Theme.s3) {
            // 완료 요약 — 누르면 메인 윈도우를 연다. 완료 목록은 거기서 본다.
            Button { openWindow() } label: {
                Label("완료 \(store.completedCount)개", systemImage: "checkmark.circle")
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .help("메인 윈도우 열기")

            Spacer()

            Text(destinationName)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .help("저장 위치: \(settings.outputDirectoryPath)")

            Spacer()

            SettingsLink {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .help("설정 (⌘,)")

            Button {
                store.save()
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .help("Reel 종료")
        }
        .padding(.horizontal, Theme.s3)
        .padding(.vertical, 8)
    }

    private var destinationName: String {
        "→ " + (settings.outputDirectory.lastPathComponent)
    }

}

// MARK: - yt-dlp 미설치 온보딩

private struct SetupBanner: View {
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            Label("yt-dlp가 필요해요", systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.orange)
            Text("터미널에서 아래 명령으로 설치하면 바로 사용할 수 있어요.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            HStack {
                Text("brew install yt-dlp ffmpeg")
                    .font(.system(size: 11, design: .monospaced))
                Spacer()
                Button(copied ? "복사됨 ✓" : "복사") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("brew install yt-dlp ffmpeg", forType: .string)
                    copied = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                }
                .controlSize(.small)
            }
            .padding(Theme.s2)
            .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.rSmall))
        }
        .padding(Theme.s3)
        .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.rField, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rField, style: .continuous)
                .strokeBorder(.orange.opacity(0.2), lineWidth: Theme.hairline)
        )
    }
}
