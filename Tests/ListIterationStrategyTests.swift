//
//  ListIterationStrategyTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore
import SwanList
import Testing

struct ListIterationStrategyTests {
    @Test
    func unlockedHandlingAllowsRemovingTheCurrentElementAndContinues() throws {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)
        let head = try #require(list.head)
        var visited: [Int] = []

        try list.forEach(strategy: .unlockedHandling) { value in
            visited.append(value)
            if value == 1 {
                try #require(canWrite(list.lock))
                list.remove(head)
                list.pushBack(4)
            }
        }

        #expect(visited == [1, 2, 3, 4])
        #expect(list.compactMap() == [2, 3, 4])
    }

    @Test
    func unlockedHandlingMayEndAtAnUnlinkedSuccessor() throws {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)
        let successor = try #require(list.head?.next)
        var visited: [Int] = []

        try list.forEach(strategy: .unlockedHandling) { value in
            visited.append(value)
            if value == 1 {
                try #require(canWrite(list.lock))
                list.remove(successor)
            }
        }

        #expect(visited == [1, 2])
        #expect(list.compactMap() == [1, 3])
    }

    @Test
    func unlockedHandlingBackwardSearchStopsAtTheFirstMatch() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)
        var visited: [Int] = []

        let result = list.first(.backward, strategy: .unlockedHandling) { value in
            #expect(canWrite(list.lock))
            visited.append(value)
            return value == 2
        }

        #expect(result == 2)
        #expect(visited == [3, 2])
        #expect(canWrite(list.lock))
    }

    @Test
    func directionalIteratorsUseTheSelectedStrategy() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2)
        var forward: [Int] = []
        var backward: [Int] = []

        list.forwardIterator(strategy: .lockedHandling, handler: { value in
            #expect(!canWrite(list.lock))
            forward.append(value)
        })
        list.backwardIterator(strategy: .unlockedHandling, handler: { value in
            #expect(canWrite(list.lock))
            backward.append(value)
        })

        #expect(forward == [1, 2])
        #expect(backward == [2, 1])
    }

    @Test
    func unlockedHandlingLeavesNoLockHeldWhenHandlerThrows() {
        let list = ForwardList<Int, RWLock>()
        list.pushFront(1)

        #expect(throws: Failure.expected) {
            try list.forEach(strategy: .unlockedHandling) { _ in
                #expect(canWrite(list.lock))
                throw Failure.expected
            }
        }
        #expect(canWrite(list.lock))
    }

    @Test
    func unlockedHandlingSkipsExpiredWeakPayloadsWithoutSweeping() {
        let list = WeakList<Value, RWLock>()
        let live = Value()
        var expired: Value? = Value()
        list.pushBack(expired).pushBack(live)
        expired = nil
        var visited: [Value?] = []

        list.forEach(strategy: .unlockedHandling) { visited.append($0) }

        #expect(visited.count == 1)
        #expect(visited.first.flatMap { $0 } === live)
        #expect(list.count == 2)
    }

    @Test
    func explicitLockedHandlingHoldsTheReadLockDuringTheCallback() {
        let list = List<Int, RWLock>()
        list.pushBack(1)

        list.forEach(strategy: .lockedHandling) { value in
            #expect(value == 1)
            #expect(!canWrite(list.lock))
        }
        #expect(canWrite(list.lock))
    }

    private func canWrite(_ lock: RWLock) -> Bool {
        guard lock.tryWriteLock() else { return false }
        lock.unlock()
        return true
    }

    private enum Failure: Error {
        case expected
    }

    private final class Value: Sendable {}
}
