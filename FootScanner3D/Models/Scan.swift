import Foundation

enum ScanType: String, CaseIterable, Identifiable, Codable {
    case leftFoot = "Left Foot"
    case rightFoot = "Right Foot"
    case bothFeet = "Both Feet"
    case ankle = "Ankle"
    case knee = "Knee"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .leftFoot: return "shoe.fill"
        case .rightFoot: return "shoe.fill"
        case .bothFeet: return "figure.walk"
        case .ankle: return "figure.stand"
        case .knee: return "figure.flexibility"
        case .other: return "cube.transparent"
        }
    }

    var scanTips: [String] {
        switch self {
        case .leftFoot, .rightFoot:
            return [
                "Place foot on a flat, well-lit surface",
                "Scan from above first, then move around the sides",
                "Try to capture the heel and toes from multiple angles",
                "Move slowly and steadily for best results"
            ]
        case .bothFeet:
            return [
                "Place both feet flat on the ground, shoulder-width apart",
                "Start scanning from above, then circle around",
                "Ensure both feet are fully in the camera view",
                "Move slowly for consistent detail on both feet"
            ]
        case .ankle:
            return [
                "Keep the ankle in a natural, relaxed position",
                "Scan from all sides including front and back",
                "Include a few inches above and below the ankle",
                "Stay about 1-2 feet away from the ankle"
            ]
        case .knee:
            return [
                "Keep the knee slightly bent in a natural position",
                "Scan from the front, sides, and back",
                "Include several inches above and below the knee",
                "Move slowly around the joint"
            ]
        case .other:
            return [
                "Position the body part on a flat, well-lit surface",
                "Scan from multiple angles for full coverage",
                "Move slowly and steadily",
                "Stay about 1-2 feet away from the subject"
            ]
        }
    }
}

struct Scan: Identifiable, Codable {
    let id: UUID
    let scanType: ScanType
    let name: String
    let date: Date
    let vertexCount: Int
    let faceCount: Int
    var notes: String

    // Not codable - stored separately
    var meshData: CapturedMeshData?

    enum CodingKeys: String, CodingKey {
        case id, scanType, name, date, vertexCount, faceCount, notes
    }

    init(id: UUID = UUID(), scanType: ScanType, name: String, date: Date = Date(),
         vertexCount: Int, faceCount: Int, notes: String = "", meshData: CapturedMeshData? = nil) {
        self.id = id
        self.scanType = scanType
        self.name = name
        self.date = date
        self.vertexCount = vertexCount
        self.faceCount = faceCount
        self.notes = notes
        self.meshData = meshData
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var meshSummary: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let verts = formatter.string(from: NSNumber(value: vertexCount)) ?? "\(vertexCount)"
        let faces = formatter.string(from: NSNumber(value: faceCount)) ?? "\(faceCount)"
        return "\(verts) vertices, \(faces) faces"
    }
}
