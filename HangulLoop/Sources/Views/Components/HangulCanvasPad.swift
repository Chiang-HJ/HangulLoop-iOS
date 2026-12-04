import SwiftUI

struct HangulCanvasPad: View {
    let character: String
    let strokeGuide: String
    let onSpeak: () -> Void

    @EnvironmentObject private var store: LearningStore
    @State private var completedStrokes: [[CGPoint]] = []
    @State private var activeStroke: [CGPoint] = []
    @State private var showTemplate = true

    var body: some View {
        let th = store.theme

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                GoogleIconLabel(title: "手寫練習區", icon: "gicon_edit", size: 16)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(th.textPrimary)
                Spacer()
                Toggle("臨摹底字", isOn: $showTemplate)
                    .labelsHidden()
                Text(showTemplate ? "描紅" : "默寫")
                    .font(.caption.weight(.medium))
                    .foregroundColor(showTemplate ? th.textSecondary : th.primary)
            }

            Text("筆順提示：\(strokeGuide)")
                .font(.caption)
                .foregroundColor(th.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ZStack {
                RoundedRectangle(cornerRadius: th.cardCornerRadius, style: .continuous)
                    .fill(th.cardAlt)
                    .overlay(
                        RoundedRectangle(cornerRadius: th.cardCornerRadius, style: .continuous)
                            .stroke(th.inkBorder, lineWidth: th.tileLineWidth)
                    )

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
                    .foregroundColor(th.textSecondary.opacity(0.32))
                }

                if showTemplate {
                    Text(character)
                        .font(.system(size: 132, weight: .regular))
                        .foregroundColor(th.textSecondary.opacity(0.22))
                        .allowsHitTesting(false)
                }

                ZStack {
                    ForEach(Array(completedStrokes.enumerated()), id: \.offset) { _, stroke in
                        strokePath(points: stroke)
                            .stroke(th.primary, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    }
                    strokePath(points: activeStroke)
                        .stroke(th.primary, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                }
                .allowsHitTesting(false)
            }
            .frame(height: 204)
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
                    GoogleIconLabel(title: "退回一筆", icon: "gicon_undo", size: 15)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .editorialCard(theme: th, cornerRadius: 10, elevated: false)
                        .foregroundColor(completedStrokes.isEmpty ? th.textSecondary.opacity(0.45) : th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                .disabled(completedStrokes.isEmpty)

                Button {
                    completedStrokes.removeAll()
                    activeStroke = []
                } label: {
                    GoogleIconLabel(title: "清除重寫", icon: "gicon_delete", size: 15)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .editorialCard(theme: th, cornerRadius: 10, elevated: false)
                        .foregroundColor((completedStrokes.isEmpty && activeStroke.isEmpty) ? th.textSecondary.opacity(0.45) : th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                .disabled(completedStrokes.isEmpty && activeStroke.isEmpty)

                Button {
                    onSpeak()
                } label: {
                    GoogleIconLabel(title: "聽發音", icon: "gicon_volume_up", size: 15)
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .editorialStampSurface(
                            theme: th,
                            background: th.primary,
                            foreground: .white,
                            cornerRadius: 10,
                            showShadow: th.isEditorial
                        )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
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
