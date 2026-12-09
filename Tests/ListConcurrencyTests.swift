//
//  ListConcurrencyTests.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation
import os
import SwanCore
import SwanList
import Testing

struct ListConcurrencyTests {
    @Test
    func concurrentPopsReturnTheOnlyElementOnce() async {
        let list = List<Int, GatedRWLock>()
        list.pushBack(42)
        list.lock.gateWrites()

        let first = Task.detached(priority: .userInitiated) { () -> Int? in list.popBack() }
        let second = Task.detached(priority: .userInitiated) { () -> Int? in list.popBack() }
        #expect(list.lock.waitForWriter())
        #expect(list.lock.waitForWriter())
        list.lock.releaseWriters(2)

        let values = await [first.value, second.value]
        #expect(values.compactMap { $0 } == [42])
        #expect(list.count == 0)
        #expect(list.head == nil)
        #expect(list.tail == nil)
    }

    @Test
    func overlappingWeakTraversalsCleanAnExpiredElementOnce() async {
        let list = WeakList<Value, GatedRWLock>()
        let head = Value(1)
        var expired: Value? = Value(2)
        let tail = Value(3)
        list.pushBack(head).pushBack(expired).pushBack(tail)
        expired = nil
        list.lock.gateWrites()

        let forward = Task.detached(priority: .userInitiated) { list.compactMap { $0?.id } }
        let backward = Task.detached(priority: .userInitiated) { list.compactMap(.backward) { $0?.id } }
        #expect(list.lock.waitForWriter())
        #expect(list.lock.waitForWriter())
        list.lock.releaseWriters(2)

        let forwardValues = await forward.value
        let backwardValues = await backward.value
        #expect(forwardValues == [1, 3])
        #expect(backwardValues == [3, 1])
        #expect(list.count == 2)
        #expect(list.head?.next === list.tail)
        #expect(list.tail?.prev === list.head)
        #expect(list.head?.prev == nil)
        #expect(list.tail?.next == nil)
        withExtendedLifetime((head, tail)) {}
    }

    @Test
    func firstAndFirstElementStopEarlyAndReleaseReadLock() {
        let list = List<Int, RWLock>()
        list.pushBack(1).pushBack(2).pushBack(3)

        var values: [Int] = []
        let first = list.first { value in
            values.append(value)
            return value == 2
        }
        #expect(first == 2)
        #expect(values == [1, 2])
        #expect(canWrite(list.lock))

        values.removeAll()
        let element = list.firstElement(.backward) { element in
            values.append(element.object)
            return element.object == 2
        }
        #expect(element === list.head?.next)
        #expect(values == [3, 2])
        #expect(canWrite(list.lock))
    }

    @Test
    func traversalHoldsOneReadLockUntilTheHandlerReturns() async {
        let list = List<Int, GatedRWLock>()
        list.pushBack(1)
        let enteredHandler = TestSignal()
        let allowHandlerToReturn = TestSignal()
        list.lock.gateWrites()

        let reader = Task.detached(priority: .userInitiated) {
            list.forEach { _ in
                enteredHandler.signal()
                #expect(allowHandlerToReturn.wait())
            }
        }
        #expect(enteredHandler.wait())
        let writer = Task.detached(priority: .userInitiated) {
            list.pushBack(2)
        }
        #expect(list.lock.waitForWriter())
        #expect(!canWrite(list.lock))
        list.lock.releaseWriters(1)
        allowHandlerToReturn.signal()

        await reader.value
        _ = await writer.value
        #expect(list.lock.readAcquisitions == 1)
        #expect(list.compactMap() == [1, 2])
    }

    @Test
    func attachingAnObserverDeliversItsSnapshotOutsideTheListLock() async {
        let list = List<Int, RWLock>()
        list.pushBack(1)
        let entered = TestSignal()
        let resume = TestSignal()
        let observed = OSAllocatedUnfairLock(initialState: [Int]())
        let observer = InsertionObserver { value in
            observed.withLock { $0.append(value) }
            if value == 1 {
                entered.signal()
                #expect(resume.wait())
            }
        }

        let attachment = Task.detached { list.attachObserver(observer) }
        #expect(entered.wait())
        let canRead = list.lock.tryReadLock()
        #expect(canRead)
        if canRead {
            list.lock.unlock()
        }
        #expect(canWrite(list.lock))

        let otherAttached = TestSignal()
        let other = InsertionObserver(id: 1) { _ in }
        let otherAttachment = Task.detached {
            list.attachObserver(other)
            list.attachObserver(observer)
            otherAttached.signal()
        }
        #expect(otherAttached.wait())
        list.pushBack(2)
        resume.signal()

        await attachment.value
        await otherAttachment.value
        #expect(observed.withLock { $0 } == [1, 2])
        withExtendedLifetime(observer) {}
    }

    @Test
    func equalObserversAreRegisteredOnceAndHeldWeakly() {
        let list = List<Int, RWLock>()
        let firstValues = OSAllocatedUnfairLock(initialState: [Int]())
        let secondValues = OSAllocatedUnfairLock(initialState: [Int]())
        var first: InsertionObserver? = InsertionObserver { value in firstValues.withLock { $0.append(value) } }
        let second = InsertionObserver { value in secondValues.withLock { $0.append(value) } }

        if let first {
            #expect(first == second)
            list.attachObserver(first)
        }
        list.pushBack(1)
        list.attachObserver(second)
        list.pushBack(2)
        #expect(secondValues.withLock { $0 }.isEmpty)

        first = nil
        list.attachObserver(second)
        list.pushBack(3)

        #expect(firstValues.withLock { $0 } == [1, 2])
        #expect(secondValues.withLock { $0 } == [1, 2, 3])
        withExtendedLifetime(second) {}
    }

    @Test
    func observerReceivesSeparateInsertionRemovalAndUpdateEvents() throws {
        let list = List<Int, RWLock>()
        let observer = MutationObserver { #expect(canWrite(list.lock)) }
        list.pushBack(1)
        list.attachObserver(observer)
        list.pushBack(2)
        let first = try #require(list.head)
        list.modifyValue(of: first) { $0 = 3 }
        _ = list.popFront() as ListElement<Int>?

        #expect(observer.events.withLock { $0 } == [
            .inserted(1), .inserted(2), .willUpdate(1), .didUpdate(3), .didRemove(3)
        ])
    }

    private final class MutationObserver: ListMutationObserver {
        typealias Element = ListElement<Int>

        enum Event: Equatable, Sendable {
            case inserted(Int)
            case didRemove(Int)
            case willUpdate(Int)
            case didUpdate(Int)
        }

        let events = OSAllocatedUnfairLock(initialState: [Event]())
        private let checkLock: @Sendable () -> Void

        init(checkLock: @escaping @Sendable () -> Void) {
            self.checkLock = checkLock
        }

        func listDidInsert(_ element: Element) {
            record(.inserted(element.object))
        }

        func listDidRemove(_ element: Element) {
            record(.didRemove(element.object))
        }

        func listWillUpdate(_ element: Element) {
            record(.willUpdate(element.object))
        }

        func listDidUpdate(_ element: Element) {
            record(.didUpdate(element.object))
        }

        private func record(_ event: Event) {
            checkLock()
            events.withLock { $0.append(event) }
        }
    }

    private final class InsertionObserver: ListMutationObserver, Hashable {
        typealias Element = ListElement<Int>

        private let id: Int
        private let onInsert: @Sendable (Int) -> Void

        init(id: Int = 0, _ onInsert: @escaping @Sendable (Int) -> Void) {
            self.id = id
            self.onInsert = onInsert
        }

        func listDidInsert(_ element: ListElement<Int>) { onInsert(element.object) }

        static func == (lhs: InsertionObserver, rhs: InsertionObserver) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    @Test
    func concurrentAppendsAndSnapshotsPreserveListTopology() async {
        let list = List<Int, RWLock>()
        let reader = Task.detached {
            var snapshots: [[Int]] = []
            for _ in 0..<24 {
                snapshots.append(list.compactMap())
                await Task.yield()
            }
            return snapshots
        }

        await withTaskGroup(of: Void.self) { writers in
            for worker in 0..<4 {
                writers.addTask {
                    for item in 0..<50 {
                        list.pushBack(worker * 50 + item)
                        await Task.yield()
                    }
                }
            }
        }
        let snapshots = await reader.value

        let final = list.compactMap()
        #expect(final.sorted() == Array(0..<200))
        #expect(list.count == final.count)
        #expect(list.compactMap(.backward) == Array(final.reversed()))
        #expect(snapshots.allSatisfy { final.starts(with: $0) })
        #expect(list.head?.prev == nil)
        #expect(list.tail?.next == nil)
        list.forwardElementIterator(handler: { element in
            if let next = element.next {
                #expect(next.prev === element)
            }
        })
    }

    private final class Value: Sendable {
        let id: Int

        init(_ id: Int) {
            self.id = id
        }
    }
}

private final class TestSignal: @unchecked Sendable {
    private let condition = NSCondition()
    private var count = 0

    func signal() {
        condition.lock()
        count += 1
        condition.signal()
        condition.unlock()
    }

    func wait() -> Bool {
        condition.lock()
        defer { condition.unlock() }
        let deadline = Date().addingTimeInterval(5)
        while count == 0 {
            guard condition.wait(until: deadline) || count > 0 else { return false }
        }
        count -= 1
        return true
    }
}

private func canWrite(_ lock: some RWLocking) -> Bool {
    guard lock.tryWriteLock() else { return false }
    lock.unlock()
    return true
}

private final class GatedRWLock: RWLocking {
    private let underlying = RWLock()
    private let gating = OSAllocatedUnfairLock(initialState: false)
    private let reads = OSAllocatedUnfairLock(initialState: 0)
    private let writerArrived = TestSignal()
    private let writerMayProceed = TestSignal()

    var readAcquisitions: Int { reads.withLock { $0 } }

    func gateWrites() {
        gating.withLock { $0 = true }
    }

    func waitForWriter() -> Bool {
        writerArrived.wait()
    }

    func releaseWriters(_ count: Int) {
        gating.withLock { $0 = false }
        for _ in 0..<count {
            writerMayProceed.signal()
        }
    }

    func readLock() {
        underlying.readLock()
        reads.withLock { $0 += 1 }
    }

    func writeLock() {
        if gating.withLock({ $0 }) {
            writerArrived.signal()
            #expect(writerMayProceed.wait())
        }
        underlying.writeLock()
    }

    func unlock() { underlying.unlock() }
    func tryReadLock() -> Bool { underlying.tryReadLock() }
    func tryWriteLock() -> Bool { underlying.tryWriteLock() }
}
