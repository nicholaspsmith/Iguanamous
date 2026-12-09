// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Nicholas Smith

import XCTest
@testable import IguanamousCore

final class VPNAndDNSMigrationTests: XCTestCase {
    func testCopiesOnlyTheAppsOwnKeys() {
        let old: [String: Any] = ["iconStyle": "dot", "hiddenFastLists": ["asia"], "fastListRankMode": "throughput",
                                  "NSStatusItem Preferred Position Item-0": 266, "throughputLastRunStarted": Date()]
        let new = VPNAndDNSMigration.values(old: old, existing: [])
        XCTAssertEqual(Set(new.keys), ["iconStyle", "hiddenFastLists", "fastListRankMode"])
    }

    func testNeverOverwritesANewValue() {
        let new = VPNAndDNSMigration.values(old: ["iconStyle": "dot", "fastListRankMode": "throughput"],
                                            existing: ["iconStyle"])
        XCTAssertEqual(Set(new.keys), ["fastListRankMode"])
    }

    func testRunsOnce() throws {
        let domain = "IguanamousTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        XCTAssertEqual(VPNAndDNSMigration.applyOnce(old: ["iconStyle": "dot"], to: defaults, domain: domain), ["iconStyle"])
        XCTAssertEqual(defaults.string(forKey: "iconStyle"), "dot")
        XCTAssertNil(VPNAndDNSMigration.applyOnce(old: ["fastListRankMode": "throughput"], to: defaults, domain: domain))
        XCTAssertNil(defaults.string(forKey: "fastListRankMode"))
    }

    func testCopiesMissingFilesOnly() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let from = root.appendingPathComponent("VPNDNSMenuBar"), to = root.appendingPathComponent("Iguanamous")
        try fm.createDirectory(at: from, withIntermediateDirectories: true)
        try fm.createDirectory(at: to, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: from.appendingPathComponent("latency.json"))
        try Data("old".utf8).write(to: from.appendingPathComponent("throughput.json"))
        try Data("new".utf8).write(to: to.appendingPathComponent("throughput.json"))
        XCTAssertEqual(VPNAndDNSMigration.copyFiles(from: from, to: to), ["latency.json"])
        XCTAssertEqual(try String(contentsOf: to.appendingPathComponent("throughput.json"), encoding: .utf8), "new")
    }
}
