//
//  ListFilteredTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListFilteredTests {
    @Test
    func filtersInOrderWithIndependentElements() {
        let list = List<Int, RWLock>()
        for item in 1...4 {
            list.pushBack(item)
        }

        let filtered: List<Int, RWLock> = list.filtered(where: { $0.isMultiple(of: 2) })
        #expect(filtered.compactMap() == [2, 4])
        #expect(filtered.compactMap(.backward) == [4, 2])
        #expect(filtered.count == 2)

        let _: Int? = filtered.popFront()
        #expect(filtered.compactMap() == [4])
        #expect(list.compactMap() == [1, 2, 3, 4])
    }

    @Test
    func noMatchesProducesAnEmptyList() {
        let list = List<Int, VoidLock>()
        #expect(list.filtered(where: { _ in true }).compactMap().isEmpty)

        list.pushBack(1)
        let filtered = list.filtered(where: { _ in false })
        #expect(filtered.head == nil)
        #expect(filtered.tail == nil)
        #expect(filtered.count == 0)
    }

    @Test
    func throwingPredicateReleasesSourceLock() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2)

        #expect(throws: Failure.expected) {
            try list.filtered(where: { item in
                if item == 2 { throw Failure.expected }
                return true
            })
        }

        let canWrite = list.lock.tryWriteLock()
        if canWrite {
            list.lock.unlock()
        }
        #expect(canWrite)
    }

    @Test
    func weakListFiltersLiveObjectsAndKeepsThemWeak() {
        let list = WeakList<Entry, RWLock>()
        let first = Entry(id: 1)
        let excluded = Entry(id: 2)
        var expired: Entry? = Entry(id: 3)
        var last: Entry? = Entry(id: 5)
        list.pushBack(first).pushBack(excluded).pushBack(expired).pushBack(last)
        expired = nil

        var visited: [Int] = []
        let filtered: WeakList<Entry, RWLock> = list.filtered { object in
            visited.append(object.id)
            return !object.id.isMultiple(of: 2)
        }
        #expect(visited == [1, 2, 5])
        #expect(filtered.compactMap { $0?.id } == [1, 5])
        #expect(filtered.head !== list.head)
        #expect(filtered.head?.object === first)

        last = nil
        #expect(filtered.tail?.object == nil)
        #expect(list.tail?.object == nil)
        withExtendedLifetime((first, excluded)) {}
    }

    @Test
    func weakListThrowingPredicateReleasesSourceLock() {
        let list = WeakList<Entry, RWLock>()
        let entry = Entry(id: 1)
        list.pushBack(entry)

        #expect(throws: Failure.expected) {
            try list.filtered { _ in throw Failure.expected }
        }

        let canWrite = list.lock.tryWriteLock()
        if canWrite {
            list.lock.unlock()
        }
        #expect(canWrite)
        withExtendedLifetime(entry) {}
    }

    private final class Entry: Sendable {
        let id: Int

        init(id: Int) {
            self.id = id
        }
    }

    private enum Failure: Error {
        case expected
    }
}
