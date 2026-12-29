// SPDX-License-Identifier: GPL-2.0-or-later
import Darwin
import Metal
import SwiftUI
import UIKit
import os

// Not in the public SDK headers. Reads this process's signing flags only.
@_silgen_name("csops")
private func csops(_ pid: pid_t, _ ops: UInt32, _ addr: UnsafeMutableRawPointer?, _ size: Int) -> Int32

private func sysString(_ name: String) -> String {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "unknown" }
    var buffer = [CChar](repeating: 0, count: size)
    guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return "unknown" }
    return String(cString: buffer)
}

private func sysInt(_ name: String) -> String {
    var value: Int64 = 0
    var size = MemoryLayout<Int64>.size
    guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return "unknown" }
    return String(value)
}

private func signingFlags() -> String {
    var flags: UInt32 = 0
    guard csops(getpid(), 0, &flags, MemoryLayout<UInt32>.size) == 0 else {
        return "Signing flags: unreadable"
    }
    return "get-task-allow: \(flags & 0x4 != 0)\nDebugger attached (needed for JIT): \(flags & 0x1000_0000 != 0)"
}

/// Reserves address space without committing memory, then releases it.
private func largestReservationGiB() -> Int {
    var best = 0
    for gib in [1, 2, 4, 8, 16, 32, 64, 128] {
        let bytes = gib << 30
        let pointer = mmap(nil, bytes, PROT_NONE, MAP_PRIVATE | MAP_ANON, -1, 0)
        if pointer == MAP_FAILED { break }
        munmap(pointer, bytes)
        best = gib
    }
    return best
}

private func metalReport() -> [String] {
    guard let device = MTLCreateSystemDefaultDevice() else { return ["Metal: no device"] }
    var metal4 = "unknown (needs iOS 26)"
    if #available(iOS 26.0, *) {
        metal4 = String(device.supportsFamily(.metal4))
    }
    return [
        "GPU: \(device.name)",
        "Apple6: \(device.supportsFamily(.apple6))",
        "Apple7: \(device.supportsFamily(.apple7))",
        "Metal 3: \(device.supportsFamily(.metal3))",
        "Metal 4: \(metal4)",
        "BC textures: \(device.supportsBCTextureCompression)",
    ]
}

private func makeReport() -> String {
    let mib: UInt64 = 1 << 20
    var lines = [
        "DroidProbe 1",
        "Model: \(sysString("hw.machine"))",
        "OS: \(ProcessInfo.processInfo.operatingSystemVersionString)",
        "CPU cores: \(ProcessInfo.processInfo.processorCount)",
        "Page size: \(sysInt("hw.pagesize"))",
        "FEAT_LSE2: \(sysInt("hw.optional.arm.FEAT_LSE2"))",
        "FEAT_I8MM: \(sysInt("hw.optional.arm.FEAT_I8MM"))",
        "Physical memory MiB: \(ProcessInfo.processInfo.physicalMemory / mib)",
        "Available to this app MiB: \(UInt64(os_proc_available_memory()) / mib)",
        "Largest reservation OK, GiB: \(largestReservationGiB())",
        signingFlags(),
    ]
    lines += metalReport()
    return lines.joined(separator: "\n")
}

@main
struct DroidProbeApp: App {
    var body: some Scene {
        WindowGroup { ProbeView() }
    }
}

struct ProbeView: View {
    @State private var report = makeReport()

    var body: some View {
        VStack(spacing: 16) {
            ScrollView {
                Text(report)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            Button("Refresh") { report = makeReport() }
            Button("Copy report") { UIPasteboard.general.string = report }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
