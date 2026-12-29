import SwiftUI

/// 빈 화면에서만 쓰는 작은 필름 세 장. 배경 탭은 아무 작업도 하지 않는다.
struct WelcomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var paste: () -> Void
    var targeted: Bool
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LandscapeFrame(index: 0).rotationEffect(.degrees(-14)).offset(x: -72, y: 6)
                LandscapeFrame(index: 2).rotationEffect(.degrees(14)).offset(x: 72, y: 6)
                LandscapeFrame(index: 1).offset(y: -12)
                Image(systemName: "arrow.down")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .frame(width: 52, height: 52)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.45), lineWidth: 1))
                    .shadow(color: .black.opacity(0.16), radius: 7, y: 4)
                    .offset(y: targeted || hovering ? 54 : 48)
            }
            .accessibilityHidden(true)
            .frame(width: 330, height: 152)
            .animation(Theme.motion(reduceMotion), value: hovering || targeted)
            Text(targeted ? "여기에 놓으세요" : "어떤 영상을 받을까요?")
                .font(.system(size: 26, weight: .bold)).padding(.top, 18)
            Text("영상, 재생목록, 채널 링크를 붙여넣거나 이 창으로 드래그하세요.")
                .foregroundStyle(.secondary).padding(.top, 8)
            Button(action: paste) {
                HStack(spacing: 12) {
                    Label("링크 붙여넣기", systemImage: "doc.on.clipboard")
                    Text("⌘V").font(.callout.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 5))
                }
                .font(.headline).padding(.horizontal, 10).padding(.vertical, 3)
            }
            .buttonStyle(ReelActionStyle())
            .padding(.top, 24).onHover { hovering = $0 }
            HStack(spacing: 10) {
                Label(settings.defaultPreset.title, systemImage: settings.defaultPreset.symbol)
                Image(systemName: "arrow.right").font(.caption2)
                Label(settings.outputDirectory.lastPathComponent, systemImage: "folder")
                    .lineLimit(1).help(settings.outputDirectoryPath)
            }
            .font(.callout).foregroundStyle(.secondary).padding(.top, 16)
            .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LandscapeFrame: View {
    let index: Int
    private let skies: [[Color]] = [
        [Color.indigo, Color(red: 0.88, green: 0.54, blue: 0.78)],
        [Color(red: 0.05, green: 0.52, blue: 0.64), Color(red: 0.62, green: 0.95, blue: 0.84)],
        [Color(red: 0.97, green: 0.37, blue: 0.28), Color(red: 1, green: 0.81, blue: 0.45)]
    ]
    var body: some View {
        let sky = skies[index]
        ZStack {
            LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom)
            Circle().fill(Color.white.opacity(0.86)).frame(width: 30, height: 30)
                .offset(x: index == 0 ? -36 : 34, y: -15)
            Canvas { context, size in
                for layer in 0...2 {
                    var ridge = Path()
                    ridge.move(to: CGPoint(x: 0, y: size.height))
                    for x in 0...Int(size.width) {
                        let phase = Double(x) / 17 + Double(index * 3 + layer * 2)
                        let y = 51 + 15 * Double(layer) + sin(phase) * 8 + cos(phase * 0.54) * 7
                        ridge.addLine(to: CGPoint(x: CGFloat(x), y: y))
                    }
                    ridge.addLine(to: CGPoint(x: size.width, y: size.height))
                    ridge.closeSubpath()
                    context.fill(ridge, with: .color(sky[0]))
                    context.fill(ridge, with: .color(.black.opacity(Double(layer) * 0.21 + 0.08)))
                }
            }
            Image(systemName: "play.fill").font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white).shadow(radius: 6).opacity(index == 1 ? 1 : 0)
        }
        .frame(width: 148, height: 96)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.48), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.19), radius: 10, y: 7)
    }
}
