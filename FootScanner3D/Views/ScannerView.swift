import SwiftUI
import ARKit
import RealityKit

struct ScannerView: View {
    @EnvironmentObject var scanManager: ScanManager
    @StateObject private var scanner = ARScannerController()
    @Environment(\.dismiss) private var dismiss

    let scanType: ScanType

    @State private var scanName: String = ""
    @State private var showNamePrompt = false
    @State private var showDiscardAlert = false

    var body: some View {
        ZStack {
            // AR View
            ARViewContainer(scanner: scanner)
                .ignoresSafeArea()

            // Overlay UI
            VStack {
                topBar
                Spacer()
                GuidanceOverlayView(
                    message: scanner.guidanceMessage,
                    progress: scanner.scanProgress,
                    vertexCount: scanner.meshVertexCount,
                    state: scanner.scanningState
                )
                bottomControls
            }
        }
        .alert("Name Your Scan", isPresented: $showNamePrompt) {
            TextField("e.g. Left Foot - March 2026", text: $scanName)
            Button("Save") {
                saveScan()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Give this scan a name so you can find it later.")
        }
        .alert("Discard Scan?", isPresented: $showDiscardAlert) {
            Button("Discard", role: .destructive) {
                dismiss()
            }
            Button("Keep Scanning", role: .cancel) { }
        } message: {
            Text("Are you sure you want to discard this scan? This cannot be undone.")
        }
        .onAppear {
            generateDefaultName()
        }
        .statusBarHidden()
    }

    private var topBar: some View {
        HStack {
            Button {
                if scanner.scanningState == .scanning || scanner.scanningState == .completed {
                    showDiscardAlert = true
                } else {
                    dismiss()
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white)
            }

            Spacer()

            Text(scanType.rawValue)
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())

            Spacer()

            // Placeholder for layout balance
            Image(systemName: "xmark.circle.fill")
                .font(.title2)
                .opacity(0)
        }
        .padding()
    }

    private var bottomControls: some View {
        VStack(spacing: 16) {
            switch scanner.scanningState {
            case .ready:
                Button {
                    scanner.startScanning()
                } label: {
                    ScanButton(title: "Start Scanning", icon: "camera.viewfinder", color: .accent)
                }

            case .scanning:
                HStack(spacing: 24) {
                    Button {
                        scanner.resetScanning()
                    } label: {
                        ScanButton(title: "Reset", icon: "arrow.counterclockwise", color: .gray)
                    }

                    Button {
                        scanner.stopScanning()
                    } label: {
                        ScanButton(title: "Finish Scan", icon: "checkmark.circle.fill", color: .green)
                    }
                }

            case .processing:
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.5)
                    .padding()

            case .completed:
                HStack(spacing: 24) {
                    Button {
                        scanner.resetScanning()
                        scanner.startScanning()
                    } label: {
                        ScanButton(title: "Rescan", icon: "arrow.counterclockwise", color: .orange)
                    }

                    Button {
                        showNamePrompt = true
                    } label: {
                        ScanButton(title: "Save Scan", icon: "square.and.arrow.down", color: .green)
                    }
                }

            case .failed:
                VStack(spacing: 12) {
                    Button {
                        scanner.resetScanning()
                        scanner.startScanning()
                    } label: {
                        ScanButton(title: "Try Again", icon: "arrow.counterclockwise", color: .orange)
                    }

                    Button {
                        dismiss()
                    } label: {
                        Text("Go Back")
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .padding(.bottom, 40)
    }

    private func generateDefaultName() {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        scanName = "\(scanType.rawValue) - \(formatter.string(from: Date()))"
    }

    private func saveScan() {
        guard let meshData = scanner.capturedMesh else { return }

        let name = scanName.isEmpty ? "\(scanType.rawValue) Scan" : scanName
        let scan = Scan(
            scanType: scanType,
            name: name,
            vertexCount: meshData.vertices.count,
            faceCount: meshData.faces.count,
            meshData: meshData
        )

        scanManager.saveScan(scan)
        dismiss()
    }
}

struct ARViewContainer: UIViewRepresentable {
    let scanner: ARScannerController

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        arView.automaticallyConfigureSession = false
        scanner.setupARView(arView)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}

struct ScanButton: View {
    let title: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(color.opacity(0.85))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
