//
//  ListSortTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListSortTests {
    @Test
    func sortKeepsEqualKeysStableAndRelinksTheOriginalElements() {
        let list = List<Entry, RWLock>()
        let original = [Entry(2, 0), Entry(1, 1), Entry(2, 2), Entry(0, 3), Entry(1, 4)]
            .map { ListElement($0) }
        for element in original {
            list.pushBack(element)
        }

        list.sort { $0.key < $1.key }

        let expected = [original[3], original[1], original[4], original[0], original[2]]
        #expect(list.compactMap(\.id) == [3, 1, 4, 0, 2])
        #expect(list.compactMap(.backward, \.id) == [2, 0, 4, 1, 3])
        #expect(list.count == expected.count)
        #expect(list.head === expected.first)
        #expect(list.tail === expected.last)
        #expect(list.head?.prev == nil)
        #expect(list.tail?.next == nil)
        for (previous, next) in zip(expected, expected.dropFirst()) {
            #expect(previous.next === next)
            #expect(next.prev === previous)
        }
    }

    @Test
    func emptyAndSingleElementListsCanBeSorted() {
        let list = List<Int, RWLock>()
        list.sort()
        #expect(list.head == nil)
        #expect(list.tail == nil)
        #expect(list.count == 0)

        let element = ListElement(42)
        list.pushBack(element)
        list.sort()
        #expect(list.head === element)
        #expect(list.tail === element)
        #expect(list.count == 1)
        #expect(element.next == nil)
        #expect(element.prev == nil)
    }

    @Test
    func forwardListSortsInEitherOrderAndKeepsItsElements() {
        let list = ForwardList<Int, RWLock>()
        let original = [3, 1, 4, 1, 2].map { ForwardListElement($0) }
        for element in original.reversed() {
            list.pushFront(element)
        }

        list.sort()
        #expect(list.compactMap() == [1, 1, 2, 3, 4])
        #expect(list.head === original[1])
        #expect(list.head?.next === original[3])

        list.sort(by: >)
        #expect(list.compactMap() == [4, 3, 2, 1, 1])
        #expect(list.head === original[2])
        #expect(original[1].next === original[3])
        #expect(original[3].next == nil)
        #expect(list.count == original.count)
    }

    private struct Entry: Sendable {
        let key: Int
        let id: Int

        init(_ key: Int, _ id: Int) {
            self.key = key
            self.id = id
        }
    }
}
