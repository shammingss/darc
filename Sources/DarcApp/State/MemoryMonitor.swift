// MemoryMonitor.swift
// DarcApp — Lightweight honest phys_footprint reader using Darwin task_info(TASK_VM_INFO).
// Polls on a coalesced 3-second leeway timer only while the window is visible.

import Darwin
import Foundation
import Observation

@MainActor
@Observable
public final class MemoryMonitor {
    public private(set) var shellFootprintMB: Double = 0
    private var timer: DispatchSourceTimer?

    public init() {
        refresh()
    }

    public var formattedShellMB: String {
        if shellFootprintMB >= 1000 {
            return String(format: "%.2f GB", shellFootprintMB / 1024.0)
        }
        return String(format: "%.0f MB", max(1, shellFootprintMB))
    }

    public func refresh() {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        if result == KERN_SUCCESS {
            let newMB = Double(info.phys_footprint) / (1024.0 * 1024.0)
            if abs(newMB - shellFootprintMB) >= 0.5 || shellFootprintMB == 0 {
                shellFootprintMB = newMB
            }
        }
    }

    public func startMonitoring() {
        stopMonitoring()
        refresh()
        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now() + 3.0, repeating: 3.0, leeway: .milliseconds(500))
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.refresh()
            }
        }
        source.resume()
        timer = source
    }

    public func stopMonitoring() {
        timer?.cancel()
        timer = nil
    }
}
