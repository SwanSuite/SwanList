//
//  ListCompactMapTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListCompactMapTests {
    @Test
    func compactMapFiltersInTraversalOrderAndSurvivesMutation() {
        let list = List<Int, RWLock>()
        for value in 1...4 {
            list.pushBack(value)
        }

        let forward = list.compactMap { $0.isMultiple(of: 2) ? $0 : nil }
        let backward = list.compactMap(.backward) { $0.isMultiple(of: 2) ? $0 : nil }
        let _: Int? = list.popFront()
        list.pushBack(6)

        #expect(forward == [2, 4])
        #expect(backward == [4, 2])
        #expect(list.compactMap() == [2, 3, 4, 6])
    }

    @Test
    func compactMapUnwrapsOptionalValuesInAForwardList() {
        let list = ForwardList<Int?, VoidLock>()
        list.pushFront(2)
        list.pushFront(nil as Int?)
        list.pushFront(1)

        #expect(list.compactMap() == [1, nil, 2])
        #expect(list.compactMap { $0 } == [1, 2])
    }

    @Test
    func backwardCompactMapCanProjectAnOptionalPropertyByKeyPath() {
        let list = List<Entry, VoidLock>()
        list.pushBack(Entry(name: "first"))
        list.pushBack(Entry(name: nil))
        list.pushBack(Entry(name: "last"))

        #expect(list.compactMap(.backward, \.name) == ["last", "first"])
    }

    @Test
    func compactMapReleasesReadLockWhenTransformThrows() {
        let list = List<Int, RWLock>()
        list.pushBack(1)

        #expect(throws: Failure.expected) {
            try list.compactMap { _ -> Int? in throw Failure.expected }
        }

        let writeLockAcquired = list.lock.tryWriteLock()
        if writeLockAcquired {
            list.lock.unlock()
        }
        #expect(writeLockAcquired)
    }

    private enum Failure: Error {
        case expected
    }

    private struct Entry: Sendable {
        let name: String?
    }
}
