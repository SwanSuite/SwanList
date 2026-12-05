//
//  ListPerformanceTests.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-10.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Dispatch
import Foundation
import os
import SwanCore
import SwanList
import Testing

extension Tag {
    @Tag static var performance: Self
}

@Suite("List benchmarks", .serialized, .tags(.performance))
struct AllPerformanceTests {
    @Test
    func sequentialAppend() {
        benchmarkAppend(VoidLock.self)
        benchmarkAppend(OSAllocatedUnfairLock<Void>.self)
        benchmarkAppend(RWLock.self)
    }

    @Test
    func concurrentTraversal() {
        benchmarkTraversal(VoidLock.self)
        benchmarkTraversal(OSAllocatedUnfairLock<Void>.self)
        benchmarkTraversal(RWLock.self)
    }

    @Test
    func concurrentAppend() {
        benchmarkConcurrentAppend(OSAllocatedUnfairLock<Void>.self)
        benchmarkConcurrentAppend(RWLock.self)
    }

    @Test
    func mixedReadWrite() {
        benchmarkMixedReadWrite(OSAllocatedUnfairLock<Void>.self)
        benchmarkMixedReadWrite(RWLock.self)
    }

    @Test
    func elementRemoval() {
        benchmarkRemoval(OSAllocatedUnfairLock<Void>.self)
        benchmarkRemoval(RWLock.self)
    }

    @Test
    func concurrentLongReadHandlers() {
        let unfairPeak = benchmarkLongReadHandlers(OSAllocatedUnfairLock<Void>.self)
        let sharedPeak = benchmarkLongReadHandlers(RWLock.self)

        #expect(unfairPeak == 1)
        #expect(sharedPeak > 1)
    }

    private func benchmarkAppend<Lock: RWLocking>(_ lock: Lock.Type) {
        let list = List<Int, Lock>()
        let count = 100_000
        measure("sequential-append", lock: lock) {
            for value in 0..<count {
                list.pushBack(value)
            }
        }
        #expect(list.count == count)
        #expect(list.head?.object == 0)
        #expect(list.tail?.object == count - 1)
    }

    private func benchmarkTraversal<Lock: RWLocking>(_ lock: Lock.Type) {
        let count = 100_000
        let workers = 4
        let rounds = 4
        let list = makeList(lock, count: count)
        let totals = OSAllocatedUnfairLock(initialState: Int64(0))
        measure("concurrent-traversal", lock: lock) {
            DispatchQueue.concurrentPerform(iterations: workers) { _ in
                var total: Int64 = 0
                for _ in 0..<rounds {
                    list.forEach { total += Int64($0) }
                }
                totals.withLock { [total] in $0 += total }
            }
        }
        let expected = Int64(count) * Int64(count - 1) / 2 * Int64(workers * rounds)
        #expect(totals.withLock { $0 } == expected)
    }

    private func benchmarkConcurrentAppend<Lock: RWLocking>(_ lock: Lock.Type) {
        let list = List<Int, Lock>()
        let workers = 4
        let countPerWorker = 25_000
        measure("concurrent-append", lock: lock) {
            DispatchQueue.concurrentPerform(iterations: workers) { worker in
                for index in 0..<countPerWorker {
                    list.pushBack(worker * countPerWorker + index)
                }
            }
        }
        #expect(list.count == workers * countPerWorker)
        #expect(list.compactMap().sorted() == Array(0..<(workers * countPerWorker)))
    }

    private func benchmarkMixedReadWrite<Lock: RWLocking>(_ lock: Lock.Type) {
        let count = 50_000
        let list = makeList(lock, count: count)
        let observedCounts = OSAllocatedUnfairLock(initialState: [Int]())
        measure("mixed-read-write", lock: lock) {
            DispatchQueue.concurrentPerform(iterations: 4) { worker in
                if worker == 0 {
                    for value in count..<(count + 1_000) {
                        list.pushBack(value)
                        let _: Int? = list.popFront()
                    }
                } else {
                    var counts: [Int] = []
                    for _ in 0..<4 {
                        var visited = 0
                        list.forEach { _ in visited += 1 }
                        counts.append(visited)
                    }
                    observedCounts.withLock { [counts] in $0.append(contentsOf: counts) }
                }
            }
        }
        let counts = observedCounts.withLock { $0 }
        #expect(counts.count == 12)
        #expect(counts.allSatisfy { (count...(count + 1)).contains($0) })
        #expect(list.compactMap() == Array(1_000..<(count + 1_000)))
    }

    private func benchmarkRemoval<Lock: RWLocking>(_ lock: Lock.Type) {
        let count = 100_000
        let list = List<Int, Lock>()
        var elements: [ListElement<Int>] = []
        for value in 0..<count {
            let element = ListElement(value)
            list.pushBack(element)
            if value.isMultiple(of: 2) {
                elements.append(element)
            }
        }

        measure("element-removal", lock: lock) {
            for element in elements {
                list.remove(element)
            }
        }
        #expect(list.count == count - elements.count)
        #expect(list.compactMap().allSatisfy { !$0.isMultiple(of: 2) })
    }

    private func benchmarkLongReadHandlers<Lock: RWLocking>(_ lock: Lock.Type) -> Int {
        let list = makeList(lock, count: 1)
        let workers = 4
        let rounds = 3
        let readership = OSAllocatedUnfairLock(initialState: Readership())
        measure("concurrent-long-read-handlers", lock: lock) {
            DispatchQueue.concurrentPerform(iterations: workers) { _ in
                for _ in 0..<rounds {
                    list.forEach { _ in
                        readership.withLock {
                            $0.active += 1
                            $0.peak = max($0.peak, $0.active)
                        }
                        // A synthetic wait isolates the cost of serializing long read handlers.
                        Thread.sleep(forTimeInterval: 0.02)
                        readership.withLock {
                            $0.active -= 1
                            $0.completed += 1
                        }
                    }
                }
            }
        }

        let result = readership.withLock { $0 }
        #expect(result.active == 0)
        #expect(result.completed == workers * rounds)
        print("Peak concurrent readers (\(lock)): \(result.peak)")
        return result.peak
    }

    private func makeList<Lock: RWLocking>(_ lock: Lock.Type, count: Int) -> List<Int, Lock> {
        let list = List<Int, Lock>()
        for value in 0..<count {
            list.pushBack(value)
        }
        return list
    }

    private func measure<Lock: RWLocking>(_ workload: String, lock: Lock.Type, _ body: () -> Void) {
        let elapsed = ContinuousClock().measure(body).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        print("SWANLIST_BENCHMARK \(workload) \(lock) \(seconds)")
    }

    private struct Readership: Sendable {
        var active = 0
        var peak = 0
        var completed = 0
    }
}
