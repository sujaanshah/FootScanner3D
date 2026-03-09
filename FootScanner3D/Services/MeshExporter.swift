import Foundation
import ModelIO

enum ExportFormat: String, CaseIterable, Identifiable {
    case stl = "STL"
    case obj = "OBJ"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .stl: return "stl"
        case .obj: return "obj"
        }
    }

    var mimeType: String {
        switch self {
        case .stl: return "application/sla"
        case .obj: return "text/plain"
        }
    }

    var description: String {
        switch self {
        case .stl: return "STL - Universal 3D printing format"
        case .obj: return "OBJ - Widely supported 3D model format"
        }
    }
}

class MeshExporter {

    static func export(mesh: CapturedMeshData, format: ExportFormat, name: String) throws -> URL {
        switch format {
        case .stl:
            return try exportSTL(mesh: mesh, name: name)
        case .obj:
            return try exportOBJ(mesh: mesh, name: name)
        }
    }

    // MARK: - STL Export (Binary for smaller file size)

    private static func exportSTL(mesh: CapturedMeshData, name: String) throws -> URL {
        let fileName = sanitizeFileName(name) + ".stl"
        let url = exportDirectory().appendingPathComponent(fileName)

        // Binary STL format
        var data = Data()

        // 80-byte header
        var header = [UInt8](repeating: 0, count: 80)
        let headerString = "FootScanner3D Export"
        let headerBytes = Array(headerString.utf8)
        for i in 0..<min(headerBytes.count, 80) {
            header[i] = headerBytes[i]
        }
        data.append(contentsOf: header)

        // Number of triangles (UInt32)
        var triangleCount = UInt32(mesh.faces.count)
        data.append(Data(bytes: &triangleCount, count: 4))

        // Each triangle: normal (3 floats) + 3 vertices (9 floats) + attribute (UInt16)
        for face in mesh.faces {
            guard face.count >= 3 else { continue }

            let v0 = mesh.vertices[Int(face[0])]
            let v1 = mesh.vertices[Int(face[1])]
            let v2 = mesh.vertices[Int(face[2])]

            // Compute face normal
            let edge1 = v1 - v0
            let edge2 = v2 - v0
            let normal = normalize(cross(edge1, edge2))

            // Normal
            appendFloat3(&data, normal)
            // Vertices
            appendFloat3(&data, v0)
            appendFloat3(&data, v1)
            appendFloat3(&data, v2)
            // Attribute byte count
            var attr: UInt16 = 0
            data.append(Data(bytes: &attr, count: 2))
        }

        try data.write(to: url)
        return url
    }

    // MARK: - OBJ Export

    private static func exportOBJ(mesh: CapturedMeshData, name: String) throws -> URL {
        let fileName = sanitizeFileName(name) + ".obj"
        let url = exportDirectory().appendingPathComponent(fileName)

        var content = "# FootScanner3D Export\n"
        content += "# \(name)\n"
        content += "# Vertices: \(mesh.vertices.count)\n"
        content += "# Faces: \(mesh.faces.count)\n"
        content += "o \(sanitizeFileName(name))\n\n"

        // Vertices
        for vertex in mesh.vertices {
            // Convert from meters to millimeters for orthotics (more practical unit)
            content += String(format: "v %.6f %.6f %.6f\n",
                            vertex.x * 1000,
                            vertex.y * 1000,
                            vertex.z * 1000)
        }

        content += "\n"

        // Normals
        for normal in mesh.normals {
            content += String(format: "vn %.6f %.6f %.6f\n",
                            normal.x, normal.y, normal.z)
        }

        content += "\n"

        // Faces (OBJ indices are 1-based)
        let hasNormals = mesh.normals.count == mesh.vertices.count
        for face in mesh.faces {
            guard face.count >= 3 else { continue }

            if hasNormals {
                let indices = face.map { "\($0 + 1)//\($0 + 1)" }.joined(separator: " ")
                content += "f \(indices)\n"
            } else {
                let indices = face.map { "\($0 + 1)" }.joined(separator: " ")
                content += "f \(indices)\n"
            }
        }

        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Helpers

    static func exportDirectory() -> URL {
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let exportDir = documentsDir.appendingPathComponent("Exports", isDirectory: true)

        if !FileManager.default.fileExists(atPath: exportDir.path) {
            try? FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        }

        return exportDir
    }

    static func sanitizeFileName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return name.unicodeScalars
            .filter { allowed.contains($0) }
            .map { String($0) }
            .joined()
            .prefix(50)
            .description
            .trimmingCharacters(in: .whitespaces)
    }

    static func fileSizeString(for url: URL) -> String {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else {
            return "Unknown size"
        }

        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }

    private static func appendFloat3(_ data: inout Data, _ value: SIMD3<Float>) {
        var x = value.x
        var y = value.y
        var z = value.z
        data.append(Data(bytes: &x, count: 4))
        data.append(Data(bytes: &y, count: 4))
        data.append(Data(bytes: &z, count: 4))
    }
}
