import SwiftUI
import SceneKit

struct ScanPreviewView: View {
    @EnvironmentObject var scanManager: ScanManager
    @Environment(\.dismiss) private var dismiss

    let scan: Scan

    @State private var showExport = false
    @State private var showDeleteAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 3D Preview
                meshPreview
                    .frame(height: 350)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                // Scan info
                scanInfoSection

                // Actions
                actionButtons
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(scan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button(role: .destructive) {
                        showDeleteAlert = true
                    } label: {
                        Label("Delete Scan", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showExport) {
            ExportView(scan: scan)
                .environmentObject(scanManager)
        }
        .alert("Delete Scan?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                scanManager.deleteScan(scan)
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will permanently delete \"\(scan.name)\" and its mesh data.")
        }
    }

    private var meshPreview: some View {
        Group {
            if let meshData = scanManager.getMeshData(for: scan) {
                SceneKitPreview(meshData: meshData)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "cube.transparent")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("3D preview unavailable")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Mesh data may have been cleared from storage")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.secondarySystemGroupedBackground))
            }
        }
    }

    private var scanInfoSection: some View {
        VStack(spacing: 12) {
            InfoRow(label: "Type", value: scan.scanType.rawValue, icon: scan.scanType.icon)
            InfoRow(label: "Date", value: scan.formattedDate, icon: "calendar")
            InfoRow(label: "Vertices", value: "\(scan.vertexCount)", icon: "dot.radiowaves.left.and.right")
            InfoRow(label: "Faces", value: "\(scan.faceCount)", icon: "triangle")

            if !scan.notes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Notes", systemImage: "note.text")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(scan.notes)
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                showExport = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Export & Share")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(.accent)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack {
            Label(label, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct SceneKitPreview: UIViewRepresentable {
    let meshData: CapturedMeshData

    func makeUIView(context: Context) -> SCNView {
        let sceneView = SCNView()
        sceneView.scene = SCNScene()
        sceneView.allowsCameraControl = true
        sceneView.autoenablesDefaultLighting = true
        sceneView.backgroundColor = UIColor.secondarySystemGroupedBackground

        let geometry = createGeometry()
        let node = SCNNode(geometry: geometry)

        // Center the mesh
        let (min, max) = node.boundingBox
        let center = SCNVector3(
            (min.x + max.x) / 2,
            (min.y + max.y) / 2,
            (min.z + max.z) / 2
        )
        node.position = SCNVector3(-center.x, -center.y, -center.z)

        let containerNode = SCNNode()
        containerNode.addChildNode(node)
        sceneView.scene?.rootNode.addChildNode(containerNode)

        // Camera
        let camera = SCNCamera()
        let cameraNode = SCNNode()
        cameraNode.camera = camera

        let size = max(max.x - min.x, max(max.y - min.y, max.z - min.z))
        cameraNode.position = SCNVector3(0, 0, size * 2)
        sceneView.scene?.rootNode.addChildNode(cameraNode)
        sceneView.pointOfView = cameraNode

        return sceneView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    private func createGeometry() -> SCNGeometry {
        // Vertices
        let vertexData = Data(bytes: meshData.vertices, count: meshData.vertices.count * MemoryLayout<SIMD3<Float>>.stride)
        let vertexSource = SCNGeometrySource(
            data: vertexData,
            semantic: .vertex,
            vectorCount: meshData.vertices.count,
            usesFloatComponents: true,
            componentsPerVector: 3,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<SIMD3<Float>>.stride
        )

        // Normals
        var sources = [vertexSource]
        if !meshData.normals.isEmpty {
            let normalData = Data(bytes: meshData.normals, count: meshData.normals.count * MemoryLayout<SIMD3<Float>>.stride)
            let normalSource = SCNGeometrySource(
                data: normalData,
                semantic: .normal,
                vectorCount: meshData.normals.count,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<SIMD3<Float>>.stride
            )
            sources.append(normalSource)
        }

        // Indices
        let allIndices: [UInt32] = meshData.faces.flatMap { $0 }
        let indexData = Data(bytes: allIndices, count: allIndices.count * MemoryLayout<UInt32>.size)
        let element = SCNGeometryElement(
            data: indexData,
            primitiveType: .triangles,
            primitiveCount: meshData.faces.count,
            bytesPerIndex: MemoryLayout<UInt32>.size
        )

        let geometry = SCNGeometry(sources: sources, elements: [element])

        let material = SCNMaterial()
        material.diffuse.contents = UIColor.systemTeal
        material.isDoubleSided = true
        material.lightingModel = .physicallyBased
        geometry.materials = [material]

        return geometry
    }
}
