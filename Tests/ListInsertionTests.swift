//
//  ListInsertionTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListInsertionTests {
    @Test
    func insertionKeepsEndpointsAndLinksInBothDirections() throws {
        let list = List<Int, RWLock>()
        list.pushBack(2).pushBack(4)
        let two = try #require(list.head)
        let four = try #require(list.tail)

        let one = try #require(list.insert(1, before: two))
        let three = try #require(list.insert(3, after: two))
        let five = try #require(list.insert(5, after: four))

        #expect(list.compactMap() == [1, 2, 3, 4, 5])
        #expect(list.compactMap(.backward) == [5, 4, 3, 2, 1])
        #expect(list.count == 5)
        #expect(list.head === one)
        #expect(list.tail === five)
        #expect(one.prev == nil)
        #expect(five.next == nil)
        #expect(three.prev === two)
        #expect(three.next === four)
    }

    @Test
    func insertionAroundCursorDoesNotMoveIt() throws {
        let list = List<Int, RWLock>()
        list.pushBack(2)
        let anchor = try #require(list.resetCursor())

        let before = try #require(list.insertBeforeCursor(1))
        let after = try #require(list.insertAfterCursor(3))

        #expect(list.cursor === anchor)
        #expect(list.cursorValue == 2)
        #expect(list.head === before)
        #expect(list.tail === after)
        #expect(list.compactMap() == [1, 2, 3])
        #expect(list.compactMap(.backward) == [3, 2, 1])
        #expect(list.count == 3)
    }

    @Test
    func cursorInsertionRequiresACurrentElement() throws {
        let list = List<Int, RWLock>()
        #expect(list.insertAfterCursor(9) == nil)

        list.pushBack(1).pushBack(2)
        let removed = try #require(list.resetCursor())
        list.remove(removed)
        #expect(list.cursor == nil)
        #expect(list.insertBeforeCursor(9) == nil)

        #expect(list.compactMap() == [2])
        #expect(list.count == 1)
        #expect(list.head === list.tail)
    }

    @Test
    func poppingTheCurrentElementClearsTheCursor() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2)
        list.resetCursor(.backward)
        let last: Int? = list.popBack()
        #expect(last == 2)
        #expect(list.insertAfterCursor(9) == nil)

        list.resetCursor()
        let first: Int? = list.popFront()
        #expect(first == 1)
        #expect(list.insertBeforeCursor(9) == nil)
        #expect(list.count == 0)
    }

    @Test
    func weakListInsertionUsesAWeakElement() throws {
        let list = WeakList<Value, RWLock>()
        let anchor = Value()
        var object: Value? = Value()
        list.pushBack(anchor)
        list.resetCursor()
        let inserted = try #require(list.insertAfterCursor(object))

        #expect(inserted.object === object)
        object = nil
        #expect(inserted.object == nil)
        #expect(list.cursor?.object === anchor)
        #expect(list.count == 2)
    }

    private final class Value: Sendable {}
}
