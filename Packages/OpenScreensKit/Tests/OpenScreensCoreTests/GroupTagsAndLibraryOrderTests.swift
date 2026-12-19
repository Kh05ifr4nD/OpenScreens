import Foundation
import Testing
@testable import OpenScreensCore

@MainActor
@Suite("Group tags and library ordering")
struct GroupTagsAndLibraryOrderTests {

    private func makeStore() -> LibraryStore {
        LibraryStore(fileURL: nil, backupsDirectory: nil)
    }

    @Test func groupTagsStayInsideTheirGroupWhileGlobalTagsSpanGroups() {
        let store = makeStore()
        let servers = store.addGroup(named: "Servers")
        let lab = store.addGroup(named: "Lab")

        store.addGroupTag("SQL", to: servers.id)
        store.addGroupTag("Backup", to: servers.id)
        store.addGroupTag("GPU", to: lab.id)

        let db = store.add(Computer(name: "DB", host: "db.local", groupID: servers.id, tags: ["SQL", "Prod"]))
        let worker = store.add(Computer(name: "GPU-1", host: "gpu.local", groupID: lab.id, tags: ["GPU", "Prod"]))
        let home = store.add(Computer(name: "Mac mini", host: "mini.local", tags: ["Home"]))

        #expect(store.groupTags(for: servers.id) == ["Backup", "SQL"])
        #expect(store.groupTags(for: lab.id) == ["GPU"])
        #expect(store.tags(in: servers.id) == ["Backup", "Prod", "SQL"])
        #expect(store.globalTags == ["Home", "Prod"])

        // A server's tag menu sees only its group's tags plus global tags, not Lab's GPU tag.
        let serverAvailable = store.availableTags(for: db)
        #expect(serverAvailable.group == ["Backup", "SQL"])
        #expect(serverAvailable.global == ["Home", "Prod"])

        let labAvailable = store.availableTags(for: worker)
        #expect(labAvailable.group == ["GPU"])
        #expect(labAvailable.global == ["Home", "Prod"])

        let ungroupedAvailable = store.availableTags(for: home)
        #expect(ungroupedAvailable.group.isEmpty)
        #expect(ungroupedAvailable.global == ["Home", "Prod"])

        // If a tag owned by Servers is also used outside Servers, it surfaces globally so it is not hidden.
        store.addTag("SQL", to: home.id)
        #expect(store.globalTags == ["Home", "Prod", "SQL"])
    }

    @Test func computerTagToggleAndGroupTagEditsAreCaseInsensitiveAndSync() throws {
        let store = makeStore()
        let servers = store.addGroup(named: "Servers")
        let vm = store.add(Computer(name: "VM-1", host: "vm1.local", groupID: servers.id))

        store.addTag("SQL", to: vm.id)
        store.addTag("sql", to: vm.id)
        #expect(store.computer(vm.id)?.tags == ["SQL"])

        store.toggleTag("Backup", on: vm.id)
        #expect(store.computer(vm.id)?.tags == ["SQL", "Backup"])

        store.toggleTag("sql", on: vm.id)
        #expect(store.computer(vm.id)?.tags == ["Backup"])

        store.addGroupTag("Print", to: servers.id)
        store.addGroupTag("print", to: servers.id)
        #expect(store.groupTags(for: servers.id) == ["Print"])

        // Group tags survive JSON encode/decode and document merge.
        let encoded = try store.document.encoded()
        let decoded = try LibraryDocument.decode(encoded)
        let peer = makeStore()
        #expect(peer.merge(decoded))
        #expect(peer.groupTags(for: servers.id) == ["Print"])

        // Removing a group tag syncs too.
        LibraryFixtures.letClockAdvance()
        store.removeGroupTag("print", from: servers.id)
        #expect(store.groupTags(for: servers.id).isEmpty)
        #expect(peer.merge(store.document))
        #expect(peer.groupTags(for: servers.id).isEmpty)
    }

    @Test func emptyGroupTagsOmitTheFieldForBackwardsCompatibility() throws {
        let plain = ComputerGroup(name: "Work")
        let data = try JSONEncoder().encode(plain)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["tags"] == nil)

        let decoded = try JSONDecoder().decode(ComputerGroup.self, from: data)
        #expect(decoded.tags.isEmpty)

        var tagged = plain
        tagged.tags = ["SQL"]
        let taggedData = try JSONEncoder().encode(tagged)
        let decodedTagged = try JSONDecoder().decode(ComputerGroup.self, from: taggedData)
        #expect(decodedTagged.tags == ["SQL"])
    }

    @Test func gridDragMoveReordersAndSyncsManualOrder() {
        let store = makeStore()
        let a = store.add(Computer(name: "A", host: "a.local"))
        let b = store.add(Computer(name: "B", host: "b.local"))
        let c = store.add(Computer(name: "C", host: "c.local"))
        let d = store.add(Computer(name: "D", host: "d.local"))

        let peer = makeStore()
        peer.merge(store.document)
        #expect(peer.computers.map(\.name) == ["A", "B", "C", "D"])

        // Drag D backwards onto B -> [A, D, B, C]
        LibraryFixtures.letClockAdvance()
        store.move(store.computers.map(\.id), moving: d.id, to: b.id)
        #expect(store.computers.map(\.name) == ["A", "D", "B", "C"])

        // Drag A forwards onto B -> [D, B, A, C]
        LibraryFixtures.letClockAdvance()
        store.move(store.computers.map(\.id), moving: a.id, to: b.id)
        #expect(store.computers.map(\.name) == ["D", "B", "A", "C"])

        // Syncing carries the reordered manual positions to the other device.
        #expect(peer.merge(store.document))
        #expect(peer.computers.map(\.name) == ["D", "B", "A", "C"])
        _ = c
    }
}
