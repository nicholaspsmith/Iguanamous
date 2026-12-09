// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import AppKit
import IguanamousCore
import StatusItemKit

/// Takes over from VPN & DNS, this app's name before 2.0.0, which parity may
/// still have installed and running when Iguanamous first starts: quits it,
/// moves its Start at Login to this app, then brings its settings and
/// measurements over once. Runs at every launch before any UI exists; with
/// the old app neither running nor installed it only checks the one-time flag.
enum VPNAndDNSCutover {
    static func run() {
        quitOldApp()
        if let bundle = NSWorkspace.shared.urlForApplication(withBundleIdentifier: VPNAndDNSMigration.oldBundleID),
           let executable = Bundle(url: bundle)?.executableURL {
            // The old app's own SMAppService entry can only be read and
            // cleared by the old binary (StatusItemKit's `--login`).
            // Iguanamous registers first, so a failure (say, run from outside
            // ~/Applications) leaves the old entry on rather than neither.
            if login(executable, "status") == "on", (try? LoginItem.setEnabled(true)) != nil {
                _ = login(executable, "off")
            }
        }
        migrate()
    }

    private static func runningOld() -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: VPNAndDNSMigration.oldBundleID)
    }

    /// Asks it to quit, waits up to 5 s, then forces it. Polls the process
    /// itself: `isTerminated` only updates on a run loop, and none runs yet.
    private static func quitOldApp() {
        let apps = runningOld()
        guard !apps.isEmpty else { return }
        let pids = apps.map(\.processIdentifier)
        apps.forEach { $0.terminate() }
        func alive() -> Bool { pids.contains { kill($0, 0) == 0 } }
        for _ in 0..<50 where alive() { usleep(100_000) }
        if alive() {
            runningOld().forEach { $0.forceTerminate() }
            for _ in 0..<10 where alive() { usleep(100_000) }
        }
    }

    /// Runs `<old executable> --login <command>` headless and returns its
    /// trimmed output, or nil if it didn't run or took over 5 s.
    private static func login(_ executable: URL, _ command: String) -> String? {
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--login", command]
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let deadline = Date().addingTimeInterval(5)
        while process.isRunning && Date() < deadline { usleep(50_000) }
        guard !process.isRunning else { process.terminate(); return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func migrate() {
        guard let domain = Bundle.main.bundleIdentifier else { return }
        let old = VPNAndDNSMigration.readDomain(VPNAndDNSMigration.oldBundleID)
        guard VPNAndDNSMigration.applyOnce(old: old, to: .standard, domain: domain) != nil,
              let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return }
        VPNAndDNSMigration.copyFiles(from: support.appendingPathComponent(VPNAndDNSMigration.oldSupportFolder),
                                     to: support.appendingPathComponent(VPNAndDNSMigration.supportFolder))
    }
}
