import SwiftUI

struct ExportView: View {
    @EnvironmentObject var scanManager: ScanManager
    @Environment(\.dismiss) private var dismiss

    let scan: Scan

    @State private var selectedFormat: ExportFormat = .obj
    @State private var isExporting = false
    @State private var exportedURL: URL?
    @State private var exportError: String?
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Scan summary
                scanSummary

                // Format picker
                formatPicker

                // Format details
                formatDetails

                Spacer()

                // Export button
                exportButton

                // Share button (after export)
                if let url = exportedURL {
                    shareButton(url: url)
                }
            }
            .padding()
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Export Scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = exportedURL {
                    ShareSheet(urls: [url])
                }
            }
            .alert("Export Error", isPresented: .constant(exportError != nil)) {
                Button("OK") { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
        }
    }

    private var scanSummary: some View {
        HStack(spacing: 16) {
            Image(systemName: scan.scanType.icon)
                .font(.title)
                .foregroundStyle(.accent)
                .frame(width: 56, height: 56)
                .background(Color.accentColor.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text(scan.name)
                    .font(.headline)
                Text(scan.meshSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(scan.formattedDate)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var formatPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Format")
                .font(.headline)

            HStack(spacing: 12) {
                ForEach(ExportFormat.allCases) { format in
                    FormatOption(
                        format: format,
                        isSelected: selectedFormat == format
                    )
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedFormat = format
                            exportedURL = nil
                        }
                    }
                }
            }
        }
    }

    private var formatDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch selectedFormat {
            case .stl:
                Label("Binary STL format", systemImage: "doc.fill")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text("Best for 3D printing and CAD software. Compact binary format with small file sizes. Universally supported by orthotics manufacturing software.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Label("Compatible with: Fusion 360, SolidWorks, Cura, PrusaSlicer, and most CAD/CAM tools", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.green)

            case .obj:
                Label("Wavefront OBJ format", systemImage: "doc.fill")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text("Widely supported 3D model format with vertex normals. Coordinates exported in millimeters for direct use in orthotics design. Human-readable text format.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Label("Compatible with: Blender, Maya, 3ds Max, Rhino, MeshLab, and most 3D software", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var exportButton: some View {
        Button {
            performExport()
        } label: {
            HStack(spacing: 8) {
                if isExporting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: exportedURL != nil ? "checkmark.circle.fill" : "arrow.down.doc.fill")
                }
                Text(exportedURL != nil ? "Exported Successfully" : "Export as \(selectedFormat.rawValue)")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(exportedURL != nil ? .green : .accent)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(isExporting)
    }

    private func shareButton(url: URL) -> some View {
        Button {
            showShareSheet = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                Text("Share \(selectedFormat.rawValue) File")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color(.secondarySystemGroupedBackground))
            .foregroundStyle(.accent)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            )
        }
    }

    private func performExport() {
        isExporting = true
        exportedURL = nil
        exportError = nil

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let url = try scanManager.exportScan(scan, format: selectedFormat)
                DispatchQueue.main.async {
                    isExporting = false
                    exportedURL = url
                }
            } catch {
                DispatchQueue.main.async {
                    isExporting = false
                    exportError = error.localizedDescription
                }
            }
        }
    }
}

struct FormatOption: View {
    let format: ExportFormat
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: format == .stl ? "cube.fill" : "square.stack.3d.up.fill")
                .font(.title2)
                .foregroundStyle(isSelected ? .white : .accent)

            Text(format.rawValue)
                .font(.headline)
                .foregroundStyle(isSelected ? .white : .primary)

            Text(format == .stl ? "Binary" : "Text")
                .font(.caption2)
                .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isSelected ? Color.clear : Color(.separator), lineWidth: 1)
        )
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: urls,
            applicationActivities: nil
        )
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
