import SwiftUI

struct ScanHistoryView: View {
    @EnvironmentObject var scanManager: ScanManager
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var filterType: ScanType?

    var filteredScans: [Scan] {
        var scans = scanManager.scans

        if let filterType = filterType {
            scans = scans.filter { $0.scanType == filterType }
        }

        if !searchText.isEmpty {
            scans = scans.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }

        return scans
    }

    var body: some View {
        NavigationStack {
            Group {
                if scanManager.scans.isEmpty {
                    emptyState
                } else {
                    scanList
                }
            }
            .navigationTitle("Scan History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search scans")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("No Scans Yet")
                .font(.title3)
                .fontWeight(.semibold)
            Text("Your 3D scans will appear here after you capture them.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private var scanList: some View {
        List {
            // Filter chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "All", isSelected: filterType == nil) {
                        filterType = nil
                    }
                    ForEach(ScanType.allCases) { type in
                        FilterChip(title: type.rawValue, isSelected: filterType == type) {
                            filterType = (filterType == type) ? nil : type
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            ForEach(filteredScans) { scan in
                NavigationLink {
                    ScanPreviewView(scan: scan)
                        .environmentObject(scanManager)
                } label: {
                    ScanHistoryRow(scan: scan)
                }
            }
            .onDelete { indexSet in
                let scansToDelete = indexSet.map { filteredScans[$0] }
                for scan in scansToDelete {
                    scanManager.deleteScan(scan)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

struct ScanHistoryRow: View {
    let scan: Scan

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: scan.scanType.icon)
                .font(.title3)
                .foregroundStyle(.accent)
                .frame(width: 36, height: 36)
                .background(Color.accentColor.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(scan.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(scan.scanType.rawValue)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.1))
                        .clipShape(Capsule())

                    Text(scan.formattedDate)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}
