import SwiftUI
import ARKit

struct HomeView: View {
    @EnvironmentObject var scanManager: ScanManager
    @State private var selectedScanType: ScanType = .bothFeet
    @State private var showScanner = false
    @State private var showHistory = false
    @State private var showLiDARAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection

                    // Scan type picker
                    scanTypePicker

                    // Tips for selected scan type
                    tipsSection

                    // Start scan button
                    startScanButton

                    // Recent scans
                    if !scanManager.scans.isEmpty {
                        recentScansSection
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Foot Scanner 3D")
            .toolbar {
                if !scanManager.scans.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            showHistory = true
                        } label: {
                            Label("History", systemImage: "clock.arrow.circlepath")
                        }
                    }
                }
            }
            .fullScreenCover(isPresented: $showScanner) {
                ScannerView(scanType: selectedScanType)
                    .environmentObject(scanManager)
            }
            .sheet(isPresented: $showHistory) {
                ScanHistoryView()
                    .environmentObject(scanManager)
            }
            .alert("LiDAR Not Available", isPresented: $showLiDARAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("This device does not have a LiDAR sensor. A LiDAR-equipped device (iPhone 12 Pro or later, iPad Pro 2020 or later) is required for 3D scanning.")
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 48))
                .foregroundStyle(.accent)
                .padding(.top, 8)

            Text("3D Body Scanner")
                .font(.title2)
                .fontWeight(.bold)

            Text("Capture accurate 3D scans of your feet and body parts for custom orthotics")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
    }

    private var scanTypePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What are you scanning?")
                .font(.headline)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(ScanType.allCases) { type in
                    ScanTypeCard(
                        type: type,
                        isSelected: selectedScanType == type
                    )
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedScanType = type
                        }
                    }
                }
            }
        }
    }

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Scanning Tips", systemImage: "lightbulb.fill")
                .font(.headline)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(selectedScanType.scanTips, id: \.self) { tip in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.caption)
                            .padding(.top, 2)
                        Text(tip)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var startScanButton: some View {
        Button {
            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                showScanner = true
            } else {
                showLiDARAlert = true
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "camera.viewfinder")
                    .font(.title3)
                Text("Start \(selectedScanType.rawValue) Scan")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(.accent)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var recentScansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Scans")
                    .font(.headline)
                Spacer()
                Button("See All") {
                    showHistory = true
                }
                .font(.subheadline)
            }

            ForEach(scanManager.scans.prefix(3)) { scan in
                NavigationLink {
                    ScanPreviewView(scan: scan)
                        .environmentObject(scanManager)
                } label: {
                    ScanRowView(scan: scan)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ScanTypeCard: View {
    let type: ScanType
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: type.icon)
                .font(.title2)
                .foregroundStyle(isSelected ? .white : .accent)

            Text(type.rawValue)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(isSelected ? .white : .primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 4)
        .background(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isSelected ? Color.clear : Color(.separator), lineWidth: 1)
        )
    }
}

struct ScanRowView: View {
    let scan: Scan

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: scan.scanType.icon)
                .font(.title3)
                .foregroundStyle(.accent)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(scan.name)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(scan.formattedDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(scan.scanType.rawValue)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.1))
                    .clipShape(Capsule())

                Text(scan.meshSummary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
