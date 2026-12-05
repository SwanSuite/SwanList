//
//  ListCursorTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListCursorTests {
    @Test
    func cursorMovesInBothDirectionsAndClearsAtTheBoundary() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)

        #expect(list.cursorValue == nil)
        #expect(list.moveCursor() == nil)
        #expect(list.resetCursor() === list.head)
        #expect(list.cursorValue == 1)
        #expect(list.moveCursor()?.object == 2)
        #expect(list.moveCursor() === list.tail)
        #expect(list.cursorValue == 3)
        #expect(list.moveCursor() == nil)
        #expect(list.cursorValue == nil)

        #expect(list.resetCursor(.backward) === list.tail)
        #expect(list.moveCursor(.backward)?.object == 2)
        #expect(list.moveCursor(.backward) === list.head)
        #expect(list.moveCursor(.backward) == nil)
        #expect(list.count == 3)
    }

    @Test
    func prefixAndPostfixOperatorsReturnDifferentPositions() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)

        #expect((list++) == nil)
        list.resetCursor()
        #expect((++list)?.object == 2)
        #expect((list++)?.object == 2)
        #expect(list.cursorValue == 3)
        #expect((--list)?.object == 2)
        #expect((list--)?.object == 2)
        #expect(list.cursorValue == 1)
        #expect((list--)?.object == 1)
        #expect(list.cursorValue == nil)
        #expect((++list) == nil)
    }

    @Test
    func operatorsAlsoMoveTheWeakListCursor() {
        let list = WeakList<Value, RWLock>()
        let value = Value()
        list.pushBack(value)
        list.resetCursor(.backward)

        #expect((list++)?.object === value)
        #expect(list.cursorValue == nil)
        #expect((--list) == nil)
    }

    @Test
    func resetAfterRemovingTheCurrentElementUsesTheNewEndpoint() {
        let list = List<Int, RWLock>()
        #expect(list.resetCursor() == nil)
        #expect(list.resetCursor(.backward) == nil)

        list.pushBack(1).pushBack(2)
        list.resetCursor()
        let _: Int? = list.popFront()

        #expect(list.resetCursor()?.object == 2)
        #expect(list.cursorValue == 2)
        #expect(list.moveCursor() == nil)
    }

    @Test
    func cursorDoesNotKeepAWeakPayloadAlive() throws {
        let list = WeakList<Value, RWLock>()
        var object: Value? = Value()
        list.pushBack(object)
        list.resetCursor()
        #expect(list.cursorValue.flatMap { $0 } === object)

        object = nil
        let payload = try #require(list.cursorValue)
        #expect(payload == nil)
        #expect(list.moveCursor() == nil)
        #expect(list.cursorValue == nil)
    }

    private final class Value: Sendable {}
}
