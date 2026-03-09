import Foundation
import Combine

class ScanManager: ObservableObject {
    @Published var scans: [Scan] = []
    @Published var exportedFiles: [URL] = []

    private let scansKey = "saved_scans"
    private var meshDataCache: [UUID: CapturedMeshData] = [:]

    init() {
        loadScans()
    }

    func saveScan(_ scan: Scan) {
        var newScan = scan
        if let meshData = scan.meshData {
            meshDataCache[scan.id] = meshData
            saveMeshData(meshData, for: scan.id)
        }
        newScan.meshData = nil
        scans.insert(newScan, at: 0)
        persistScans()
    }

    func deleteScan(_ scan: Scan) {
        scans.removeAll { $0.id == scan.id }
        meshDataCache.removeValue(forKey: scan.id)
        deleteMeshData(for: scan.id)
        persistScans()
    }

    func getMeshData(for scan: Scan) -> CapturedMeshData? {
        if let cached = meshDataCache[scan.id] {
            return cached
        }
        if let loaded = loadMeshData(for: scan.id) {
            meshDataCache[scan.id] = loaded
            return loaded
        }
        return nil
    }

    func exportScan(_ scan: Scan, format: ExportFormat) throws -> URL {
        guard let meshData = getMeshData(for: scan) else {
            throw ExportError.noMeshData
        }

        let url = try MeshExporter.export(mesh: meshData, format: format, name: scan.name)
        if !exportedFiles.contains(url) {
            exportedFiles.append(url)
        }
        return url
    }

    func cleanupExports() {
        for url in exportedFiles {
            try? FileManager.default.removeItem(at: url)
        }
        exportedFiles.removeAll()
    }

    // MARK: - Persistence

    private func persistScans() {
        if let data = try? JSONEncoder().encode(scans) {
            UserDefaults.standard.set(data, forKey: scansKey)
        }
    }

    private func loadScans() {
        guard let data = UserDefaults.standard.data(forKey: scansKey),
              let saved = try? JSONDecoder().decode([Scan].self, from: data) else {
            return
        }
        scans = saved
    }

    // MARK: - Mesh Data Storage

    private func meshDataURL(for id: UUID) -> URL {
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let meshDir = documentsDir.appendingPathComponent("MeshData", isDirectory: true)
        if !FileManager.default.fileExists(atPath: meshDir.path) {
            try? FileManager.default.createDirectory(at: meshDir, withIntermediateDirectories: true)
        }
        return meshDir.appendingPathComponent("\(id.uuidString).meshdata")
    }

    private func saveMeshData(_ meshData: CapturedMeshData, for id: UUID) {
        let url = meshDataURL(for: id)

        var data = Data()

        // Vertex count
        var vertexCount = Int32(meshData.vertices.count)
        data.append(Data(bytes: &vertexCount, count: 4))

        // Vertices
        for vertex in meshData.vertices {
            var v = vertex
            data.append(Data(bytes: &v, count: MemoryLayout<SIMD3<Float>>.size))
        }

        // Face count
        var faceCount = Int32(meshData.faces.count)
        data.append(Data(bytes: &faceCount, count: 4))

        // Faces
        for face in meshData.faces {
            var count = Int32(face.count)
            data.append(Data(bytes: &count, count: 4))
            for index in face {
                var idx = index
                data.append(Data(bytes: &idx, count: 4))
            }
        }

        // Normal count
        var normalCount = Int32(meshData.normals.count)
        data.append(Data(bytes: &normalCount, count: 4))

        // Normals
        for normal in meshData.normals {
            var n = normal
            data.append(Data(bytes: &n, count: MemoryLayout<SIMD3<Float>>.size))
        }

        try? data.write(to: url)
    }

    private func loadMeshData(for id: UUID) -> CapturedMeshData? {
        let url = meshDataURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }

        var offset = 0

        // Vertex count
        let vertexCount = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: Int32.self) }
        offset += 4

        // Vertices
        var vertices: [SIMD3<Float>] = []
        let vertexSize = MemoryLayout<SIMD3<Float>>.size
        for _ in 0..<vertexCount {
            let vertex = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: SIMD3<Float>.self) }
            vertices.append(vertex)
            offset += vertexSize
        }

        // Face count
        let faceCount = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: Int32.self) }
        offset += 4

        // Faces
        var faces: [[UInt32]] = []
        for _ in 0..<faceCount {
            let count = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: Int32.self) }
            offset += 4
            var face: [UInt32] = []
            for _ in 0..<count {
                let idx = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) }
                face.append(idx)
                offset += 4
            }
            faces.append(face)
        }

        // Normal count
        guard offset < data.count else {
            return CapturedMeshData(vertices: vertices, faces: faces, normals: [])
        }
        let normalCount = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: Int32.self) }
        offset += 4

        // Normals
        var normals: [SIMD3<Float>] = []
        for _ in 0..<normalCount {
            let normal = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: SIMD3<Float>.self) }
            normals.append(normal)
            offset += vertexSize
        }

        return CapturedMeshData(vertices: vertices, faces: faces, normals: normals)
    }

    private func deleteMeshData(for id: UUID) {
        let url = meshDataURL(for: id)
        try? FileManager.default.removeItem(at: url)
    }
}

enum ExportError: LocalizedError {
    case noMeshData
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .noMeshData:
            return "No mesh data available for this scan. The scan data may have been lost."
        case .exportFailed(let reason):
            return "Export failed: \(reason)"
        }
    }
}
