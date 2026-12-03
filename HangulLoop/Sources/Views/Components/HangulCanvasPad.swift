import SwiftUI

struct HangulCanvasPad: View {
    let character: String
    let strokeGuide: String
    let onSpeak: () -> Void

    @State private var completedStrokes: [[CGPoint]] = []
    @State private var activeStroke: [CGPoint] = []
    @State private var showTemplate = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("手寫練習區", systemImage: "pencil.tip.crop.circle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Toggle("臨摹底字", isOn: $showTemplate)
                    .labelsHidden()
                Text(showTemplate ? "描紅" : "默寫")
                    .font(.caption.weight(.medium))
                    .foregroundColor(showTemplate ? .secondary : .accentColor)
            }

            Text("筆順提示：\(strokeGuide)")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(.tertiarySystemBackground))

                // 十字輔助參考線
                GeometryReader { geo in
                    Path { path in
                        let w = geo.size.width
                        let h = geo.size.height
                        path.move(to: CGPoint(x: w / 2, y: 12))
                        path.addLine(to: CGPoint(x: w / 2, y: h - 12))
                        path.move(to: CGPoint(x: 12, y: h / 2))
                        path.addLine(to: CGPoint(x: w - 12, y: h / 2))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    .foregroundColor(Color.secondary.opacity(0.35))
                }

                if showTemplate {
                    Text(character)
                        .font(.system(size: 132, weight: .regular))
                        .foregroundColor(Color.secondary.opacity(0.22))
                        .allowsHitTesting(false)
                }

                // 已完成的筆畫與正在畫的筆畫
                ZStack {
                    ForEach(Array(completedStrokes.enumerated()), id: \.offset) { _, stroke in
                        strokePath(points: stroke)
                            .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    }
                    strokePath(points: activeStroke)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                }
                .allowsHitTesting(false)
            }
            .frame(height: 210)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        activeStroke.append(value.location)
                    }
                    .onEnded { _ in
                        if !activeStroke.isEmpty {
                            completedStrokes.append(activeStroke)
                            activeStroke = []
                        }
                    }
            )

            HStack(spacing: 10) {
                Button {
                    if !completedStrokes.isEmpty {
                        completedStrokes.removeLast()
                    }
                } label: {
                    Label("退回一筆", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .disabled(completedStrokes.isEmpty)

                Button {
                    completedStrokes.removeAll()
                    activeStroke = []
                } label: {
                    Label("清除重寫", systemImage: "trash")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .disabled(completedStrokes.isEmpty && activeStroke.isEmpty)

                Button {
                    onSpeak()
                } label: {
                    Label("聽發音", systemImage: "speaker.wave.2.fill")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .onChange(of: character) { _ in
            completedStrokes.removeAll()
            activeStroke = []
        }
    }

    private func strokePath(points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        if points.count == 1 {
            path.addLine(to: CGPoint(x: first.x + 0.5, y: first.y + 0.5))
        } else {
            for pt in points.dropFirst() {
                path.addLine(to: pt)
            }
        }
        return path
    }
}
