import SwiftUI

struct GuidanceOverlayView: View {
    let message: String
    let progress: Float
    let vertexCount: Int
    let state: ScanningState

    var body: some View {
        VStack(spacing: 12) {
            // Guidance message
            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            if state == .scanning {
                // Progress and stats
                VStack(spacing: 8) {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(.accent)

                    HStack {
                        Label {
                            Text(formattedVertexCount)
                                .font(.caption2)
                        } icon: {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.caption2)
                        }

                        Spacer()

                        Text(qualityLabel)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundStyle(qualityColor)
                    }
                    .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var formattedVertexCount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return "\(formatter.string(from: NSNumber(value: vertexCount)) ?? "0") points"
    }

    private var qualityLabel: String {
        if vertexCount < 1000 { return "Low Detail" }
        if vertexCount < 10000 { return "Medium Detail" }
        if vertexCount < 30000 { return "Good Detail" }
        return "High Detail"
    }

    private var qualityColor: Color {
        if vertexCount < 1000 { return .red }
        if vertexCount < 10000 { return .orange }
        if vertexCount < 30000 { return .yellow }
        return .green
    }
}
