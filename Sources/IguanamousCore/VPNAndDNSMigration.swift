// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import Foundation

/// Iguanamous was called VPN & DNS until 2.0.0, under another bundle ID, so
/// its settings and measurements lived in that app's defaults domain and
/// Application Support folder. They are brought over once, on the first
/// launch after the old app has quit (so the snapshot is final), and only
/// where Iguanamous has nothing of its own. The old domain and folder are
/// left in place: they go when the old app is uninstalled.
public enum VPNAndDNSMigration {
    public static let oldBundleID = "com.nicholaspsmith.VPNDNSMenuBar"
    /// Set in Iguanamous's domain once the copy has run.
    public static let doneKey = "migratedFromVPNAndDNS"
    public static let oldSupportFolder = "VPNDNSMenuBar"
    public static let supportFolder = "Iguanamous"

    /// Every UserDefaults key the app reads (`App.IconStyle`, `FastList`
    /// hiding and `RankMode`). `NSStatusItem …` positions never move: they
    /// describe the old app's own item.
    public static let copiedKeys = ["iconStyle", "hiddenFastLists", "fastListRankMode"]

    /// The measurement files the app keeps in Application Support.
    public static let copiedFiles = ["latency.json", "throughput.json", "down-cities.json"]

    /// Keys to write into the new domain: `old` is the old domain, `existing`
    /// the keys the new one already has.
    public static func values(old: [String: Any], existing: Set<String>) -> [String: Any] {
        var result: [String: Any] = [:]
        for key in copiedKeys where !existing.contains(key) {
            if let value = old[key] { result[key] = value }
        }
        return result
    }

    /// Copies `copiedKeys` from `old` into `defaults` (whose persistent domain
    /// is `domain`) unless `doneKey` is already set there, then sets it.
    /// Returns the keys written, or nil when it had already run.
    @discardableResult
    public static func applyOnce(old: [String: Any], to defaults: UserDefaults, domain: String) -> [String]? {
        let existing = defaults.persistentDomain(forName: domain) ?? [:]
        guard existing[doneKey] as? Bool != true else { return nil }
        let new = values(old: old, existing: Set(existing.keys))
        for (key, value) in new { defaults.set(value, forKey: key) }
        defaults.set(true, forKey: doneKey)
        return new.keys.sorted()
    }

    /// Copies each of `copiedFiles` from `from` into `to` where `to` has no
    /// file of that name. Returns the names copied.
    @discardableResult
    public static func copyFiles(from: URL, to: URL, fileManager: FileManager = .default) -> [String] {
        var copied: [String] = []
        for name in copiedFiles {
            let source = from.appendingPathComponent(name)
            let target = to.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: source.path),
                  !fileManager.fileExists(atPath: target.path) else { continue }
            do {
                try fileManager.createDirectory(at: to, withIntermediateDirectories: true)
                try fileManager.copyItem(at: source, to: target)
                copied.append(name)
            } catch {
                continue
            }
        }
        return copied
    }

    /// One domain's own keys for the current user, any host, with nothing
    /// from the global or registration domains mixed in.
    public static func readDomain(_ domain: String) -> [String: Any] {
        let all = CFPreferencesCopyMultiple(nil, domain as CFString,
                                            kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return all as? [String: Any] ?? [:]
    }
}
