import SwiftUI

/// 목록·격자·메뉴바가 상태와 작업을 공유한다.
struct DownloadCardView: View {
    @Environment(QueueStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let task: DownloadTask
    var row = false
    var compact = false

    @State private var hovering = false

    var body: some View {
        Group {
            if row {
                HStack(spacing: compact ? 10 : 16) {
                    Thumbnail(url: task.thumbnailURL, width: compact ? 80 : 128, height: compact ? 45 : 72,
                              duration: Fmt.duration(task.durationSeconds))
                    VStack(alignment: .leading, spacing: compact ? 4 : 7) {
                        title
                        if !compact { metaLine }
                        if task.state.isActive { progress }
                        if task.state == .failed { errorText }
                        if compact { status }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if !compact { status.frame(width: 94, alignment: .trailing) }
                    if compact { primaryAction } else { quickActions.frame(width: 56) }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    thumbnail
                    progress.opacity(task.state.isActive ? 1 : 0).accessibilityHidden(!task.state.isActive)
                    title
                    HStack {
                        metaLine
                        Spacer(minLength: 4)
                        status
                    }
                    if task.state == .failed { errorText }
                }
            }
        }
        .padding(compact ? 6 : 10)
        .background(hovering ? Theme.rowFillHover : Theme.fieldFill, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.hairlineColor, lineWidth: 0.5))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture(count: compact ? 1 : 2) { if task.state == .completed { store.openFile(task) } }
        .onHover { hovering = $0 }
        .animation(Theme.motion(reduceMotion), value: hovering)
        .contextMenu { contextItems }
    }

    private var title: some View {
        Text(task.title).font(.system(size: compact ? 12 : 14, weight: .semibold))
            .lineLimit(compact ? 1 : 2, reservesSpace: !row).help(task.title)
    }

    private var progress: some View {
        ThinProgressBar(value: task.progress, tint: task.state.tint,
                        indeterminate: task.state == .encoding || task.metaPhase == .extracting)
    }

    @ViewBuilder private var status: some View {
        if task.metaPhase == .extracting {
            Text("준비 중").foregroundStyle(.secondary).font(.caption)
        } else if task.state == .downloading {
            Text("\(Int(task.progress * 100))%").font(Theme.percent).monospacedDigit()
        } else {
            StateChip(state: task.state)
        }
    }

    @ViewBuilder private var errorText: some View {
        if let message = task.errorMessage {
            Text(errorSummary(message)).font(.caption).foregroundStyle(.red).lineLimit(compact ? 1 : 2).help(message)
        }
    }

    @ViewBuilder private var primaryAction: some View {
        switch task.state {
        case .downloading: QuickIconButton(symbol: "pause.fill", help: "일시정지") { store.pause(task) }
        case .paused: QuickIconButton(symbol: "play.fill", help: "재개") { store.resume(task) }
        case .encoding, .queued: QuickIconButton(symbol: "xmark", help: "취소") { store.cancel(task) }
        case .completed: QuickIconButton(symbol: "magnifyingglass", help: "Finder에서 보기") { store.revealInFinder(task) }
        case .failed, .cancelled: QuickIconButton(symbol: "arrow.clockwise", help: "다시 시도") { store.retry(task) }
        }
    }

    // MARK: - 썸네일 (폭에 맞춰 16:9)

    private var thumbnail: some View {
        Color.clear
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    Thumbnail(url: task.thumbnailURL,
                              width: geo.size.width, height: geo.size.height,
                              duration: Fmt.duration(task.durationSeconds))
                }
            }
            .overlay(alignment: .topTrailing) {
                if hovering {
                    quickActions
                        .padding(Theme.s1)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(Theme.s1)
                        .transition(.opacity)
                }
            }
    }

    // MARK: - 메타 라인 (상태별 분기 — 결정은 DownloadTask.metaPhase가, 렌더링만 여기서)

    @ViewBuilder private var metaLine: some View {
        HStack(spacing: Theme.s2) {
            if row {
                Label(task.options.preset.shortTitle, systemImage: task.options.preset.symbol)
                Text("·")
            }
            switch task.metaPhase {
            case .extracting:
                // 추출 단계(웨이브페이지·player API 수신 중) — 바이트가 흐르기 전이라
                // 0%로 멈춰 보이던 문제. (#11)
                Text("영상 정보 가져오는 중…")
            case .downloading(let size, let speed, let eta):
                if !size.isEmpty { Text(size) }
                if !speed.isEmpty { Text(speed) }
                if !eta.isEmpty { Text(eta) }
            case .encoding:
                Text("병합·변환 중")
            case .completed(let subtitle):
                if !subtitle.isEmpty && !task.options.preset.isAudioOnly { Text(subtitle) }
                else { Text(task.options.outputDirectory.lastPathComponent) }
            case .waiting(let retry):
                if let retry {
                    Text(retry)
                } else if row {
                    Text("순서 대기 중")
                } else {
                    Text(task.options.preset.title)
                }
            case .paused(let percent):
                Text("\(percent)%까지 받음")
            case .failed:
                if !task.metaSubtitle.isEmpty { Text(task.metaSubtitle) }
            }
        }
        .font(Theme.rowMeta).monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    // MARK: - 호버 빠른 동작 (상태별로 유효한 것만)

    @ViewBuilder private var quickActions: some View {
        HStack(spacing: Theme.s1) {
            switch task.state {
            case .downloading:
                QuickIconButton(symbol: "pause.fill", help: "일시정지") { store.pause(task) }
                QuickIconButton(symbol: "xmark", help: "취소") { store.cancel(task) }
            case .paused:
                QuickIconButton(symbol: "play.fill", help: "재개") { store.resume(task) }
                QuickIconButton(symbol: "xmark", help: "취소") { store.cancel(task) }
            case .encoding:
                QuickIconButton(symbol: "xmark", help: "취소") { store.cancel(task) }
            case .queued:
                QuickIconButton(symbol: "xmark", help: "대기열에서 제거") { store.cancel(task) }
            case .completed:
                QuickIconButton(symbol: "play.fill", help: "열기") { store.openFile(task) }
                QuickIconButton(symbol: "magnifyingglass", help: "Finder에서 보기") { store.revealInFinder(task) }
            case .failed, .cancelled:
                QuickIconButton(symbol: "arrow.clockwise", help: "다시 시도") { store.retry(task) }
                QuickIconButton(symbol: "trash", help: "목록에서 제거") { store.remove(task) }
            }
        }
    }

    // MARK: - 컨텍스트 메뉴 (우클릭)

    @ViewBuilder private var contextItems: some View {
        if task.state == .downloading { Button("일시정지") { store.pause(task) } }
        if task.state == .paused { Button("재개") { store.resume(task) } }
        if task.state.isActive || task.state == .paused || task.state == .queued {
            Button("취소") { store.cancel(task) }
        }
        if task.state.isRestartable { Button("다시 시도") { store.retry(task) } }
        if task.state == .completed {
            Button("열기") { store.openFile(task) }
            Button("Finder에서 보기") { store.revealInFinder(task) }
        }
        if let message = task.errorMessage, task.state == .failed {
            Button("오류 내용 복사") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(message, forType: .string)
            }
        }
        Button("원본 링크 복사") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(task.url, forType: .string)
        }
        Divider()
        Button("목록에서 제거", role: .destructive) { store.remove(task) }
    }

    /// 긴 yt-dlp 에러에서 사람에게 유의미한 첫 줄만.
    private func errorSummary(_ message: String) -> String {
        let lines = message.split(whereSeparator: \.isNewline)
        if let errorLine = lines.first(where: { $0.contains("ERROR") }) {
            return String(errorLine).replacingOccurrences(of: "ERROR: ", with: "")
        }
        return String(lines.first ?? "알 수 없는 오류")
    }
}
