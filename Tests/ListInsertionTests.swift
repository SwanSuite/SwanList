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
    func plusEqualsPrependsAValue() {
        let list = List<Int, RWLock>()
        list.pushBack(2)

        let result = 1 += list

        #expect(result === list)
        #expect(list.compactMap() == [1, 2])
    }

    @Test(arguments: [ListInsertionStrategy.checked, .assumingMembership])
    func insertionKeepsEndpointsAndLinksInBothDirections(strategy: ListInsertionStrategy) throws {
        let list = List<Int, RWLock>()
        list.pushBack(2).pushBack(4)
        let two = try #require(list.head)
        let four = try #require(list.tail)

        let one = try #require(list.insert(1, before: two, strategy: strategy))
        let three = try #require(list.insert(3, after: two, strategy: strategy))
        let five = try #require(list.insert(5, after: four, strategy: strategy))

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

    @Test(arguments: [ListInsertionStrategy.checked, .assumingMembership])
    func insertionAroundCursorDoesNotMoveIt(strategy: ListInsertionStrategy) throws {
        let list = List<Int, RWLock>()
        list.pushBack(2)
        let anchor = try #require(list.resetCursor())

        let before = try #require(list.insertBeforeCursor(1, strategy: strategy))
        let after = try #require(list.insertAfterCursor(3, strategy: strategy))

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
    func defaultInsertionRejectsForeignAndDetachedElements() throws {
        let list = List<Int, RWLock>()
        let other = List<Int, RWLock>()
        list.pushBack(1).pushBack(2)
        other.pushBack(3)
        let foreign = try #require(other.head)
        let removed = try #require(list.head)
        list.remove(removed)

        let insertBefore: (Int, ListElement<Int>) -> ListElement<Int>? = list.insert(_:before:)
        #expect(insertBefore(9, foreign) == nil)
        #expect(list.insert(9, after: removed) == nil)

        list.cursor = foreign
        #expect(list.insertBeforeCursor(9) == nil)
        #expect(list.insertAfterCursor(9) == nil)
        #expect(list.compactMap() == [2])
        #expect(list.count == 1)
        #expect(other.compactMap() == [3])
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
