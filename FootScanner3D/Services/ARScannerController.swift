import ARKit
import RealityKit
import Combine
import SwiftUI

enum ScanningState: Equatable {
    case ready
    case scanning
    case processing
    case completed
    case failed(String)

    static func == (lhs: ScanningState, rhs: ScanningState) -> Bool {
        switch (lhs, rhs) {
        case (.ready, .ready), (.scanning, .scanning),
             (.processing, .processing), (.completed, .completed):
            return true
        case (.failed(let a), .failed(let b)):
            return a == b
        default:
            return false
        }
    }
}

struct CapturedMeshData {
    var vertices: [SIMD3<Float>]
    var faces: [[UInt32]]
    var normals: [SIMD3<Float>]
}

class ARScannerController: NSObject, ObservableObject {
    @Published var scanningState: ScanningState = .ready
    @Published var meshVertexCount: Int = 0
    @Published var scanProgress: Float = 0.0
    @Published var guidanceMessage: String = "Point your camera at your feet to begin"

    private var arView: ARView?
    private var meshAnchors: [ARMeshAnchor] = []
    private var scanStartTime: Date?
    private let minimumScanDuration: TimeInterval = 3.0

    var capturedMesh: CapturedMeshData?

    func setupARView(_ arView: ARView) {
        self.arView = arView
        arView.session.delegate = self
        arView.environment.sceneUnderstanding.options.insert(.occlusion)
        arView.debugOptions.insert(.showSceneUnderstanding)
    }

    func startScanning() {
        guard let arView = arView else { return }

        let configuration = ARWorldTrackingConfiguration()
        configuration.sceneReconstruction = .mesh
        configuration.environmentTexturing = .automatic
        configuration.planeDetection = [.horizontal]

        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics.insert(.sceneDepth)
        }

        arView.session.run(configuration, options: [.removeExistingAnchors, .resetTracking])
        scanningState = .scanning
        meshAnchors = []
        meshVertexCount = 0
        scanProgress = 0.0
        scanStartTime = Date()
        guidanceMessage = "Slowly move around your feet to capture all angles"
    }

    func stopScanning() {
        scanningState = .processing
        guidanceMessage = "Processing your scan..."
        processMeshAnchors()
    }

    func resetScanning() {
        arView?.session.pause()
        scanningState = .ready
        meshAnchors = []
        meshVertexCount = 0
        scanProgress = 0.0
        capturedMesh = nil
        guidanceMessage = "Point your camera at your feet to begin"
    }

    private func processMeshAnchors() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            var allVertices: [SIMD3<Float>] = []
            var allFaces: [[UInt32]] = []
            var allNormals: [SIMD3<Float>] = []

            for anchor in self.meshAnchors {
                let geometry = anchor.geometry
                let transform = anchor.transform

                // Extract vertices and transform to world space
                let vertexBuffer = geometry.vertices
                let vertexCount = vertexBuffer.count
                let vertexStride = vertexBuffer.stride
                let vertexOffset = vertexBuffer.offset

                let baseOffset = UInt32(allVertices.count)

                for i in 0..<vertexCount {
                    let byteOffset = vertexOffset + (vertexStride * i)
                    let localPosition: SIMD3<Float> = vertexBuffer.buffer.contents()
                        .advanced(by: byteOffset)
                        .assumingMemoryBound(to: SIMD3<Float>.self)
                        .pointee

                    let worldPosition4 = transform * SIMD4<Float>(localPosition.x, localPosition.y, localPosition.z, 1.0)
                    allVertices.append(SIMD3<Float>(worldPosition4.x, worldPosition4.y, worldPosition4.z))
                }

                // Extract normals
                let normalBuffer = geometry.normals
                let normalStride = normalBuffer.stride
                let normalOffset = normalBuffer.offset

                for i in 0..<normalBuffer.count {
                    let byteOffset = normalOffset + (normalStride * i)
                    let localNormal: SIMD3<Float> = normalBuffer.buffer.contents()
                        .advanced(by: byteOffset)
                        .assumingMemoryBound(to: SIMD3<Float>.self)
                        .pointee

                    let rotationMatrix = simd_float3x3(
                        SIMD3<Float>(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z),
                        SIMD3<Float>(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z),
                        SIMD3<Float>(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
                    )
                    let worldNormal = rotationMatrix * localNormal
                    allNormals.append(normalize(worldNormal))
                }

                // Extract face indices
                let faceBuffer = geometry.faces
                let faceCount = faceBuffer.count
                let indexCountPerFace = faceBuffer.indexCountPerPrimitive
                let bytesPerIndex = faceBuffer.bytesPerIndex

                for i in 0..<faceCount {
                    var faceIndices: [UInt32] = []
                    for j in 0..<indexCountPerFace {
                        let indexOffset = (i * indexCountPerFace + j) * bytesPerIndex
                        let ptr = faceBuffer.buffer.contents().advanced(by: indexOffset)

                        let index: UInt32
                        if bytesPerIndex == 4 {
                            index = ptr.assumingMemoryBound(to: UInt32.self).pointee
                        } else {
                            index = UInt32(ptr.assumingMemoryBound(to: UInt16.self).pointee)
                        }
                        faceIndices.append(baseOffset + index)
                    }
                    allFaces.append(faceIndices)
                }
            }

            let meshData = CapturedMeshData(
                vertices: allVertices,
                faces: allFaces,
                normals: allNormals
            )

            DispatchQueue.main.async {
                self.capturedMesh = meshData
                if allVertices.isEmpty {
                    self.scanningState = .failed("No mesh data captured. Make sure you're using a device with LiDAR.")
                    self.guidanceMessage = "Scan failed - no data captured"
                } else {
                    self.scanningState = .completed
                    self.guidanceMessage = "Scan complete! \(allVertices.count) points captured"
                }
                self.arView?.session.pause()
            }
        }
    }
}

extension ARScannerController: ARSessionDelegate {
    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        for anchor in anchors {
            if let meshAnchor = anchor as? ARMeshAnchor {
                meshAnchors.append(meshAnchor)
                updateMeshStats()
            }
        }
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        for anchor in anchors {
            if let meshAnchor = anchor as? ARMeshAnchor {
                if let index = meshAnchors.firstIndex(where: { $0.identifier == meshAnchor.identifier }) {
                    meshAnchors[index] = meshAnchor
                } else {
                    meshAnchors.append(meshAnchor)
                }
                updateMeshStats()
            }
        }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        meshAnchors.removeAll { anchor in
            anchors.contains(where: { $0.identifier == anchor.identifier })
        }
        updateMeshStats()
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.scanningState = .failed(error.localizedDescription)
            self.guidanceMessage = "Error: \(error.localizedDescription)"
        }
    }

    private func updateMeshStats() {
        let totalVertices = meshAnchors.reduce(0) { $0 + $1.geometry.vertices.count }
        DispatchQueue.main.async {
            self.meshVertexCount = totalVertices

            // Progress based on mesh density and time
            let timeProgress: Float
            if let start = self.scanStartTime {
                timeProgress = min(Float(Date().timeIntervalSince(start) / 30.0), 0.5)
            } else {
                timeProgress = 0
            }

            let densityProgress = min(Float(totalVertices) / 50000.0, 0.5)
            self.scanProgress = timeProgress + densityProgress

            // Update guidance based on progress
            if totalVertices < 1000 {
                self.guidanceMessage = "Move closer to your feet and scan slowly"
            } else if totalVertices < 10000 {
                self.guidanceMessage = "Good! Keep moving around to capture more detail"
            } else if totalVertices < 30000 {
                self.guidanceMessage = "Great coverage! Capture the sides and bottom if possible"
            } else {
                self.guidanceMessage = "Excellent scan! You can stop when ready"
            }
        }
    }
}
