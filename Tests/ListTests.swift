//
//  ListTests.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-07-18.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//


import Testing
import Foundation
import os
import SwanCore
import SwanList

// MARK: - Mock Test Entity

final class A: Sendable {
    let id = UUID()
}

extension A: Equatable {
    static func == (lhs: A, rhs: A) -> Bool {
        lhs.id == rhs.id
    }
}

// ============================================
// MARK: - Structural Mutation Validation Suite
// ============================================

@Suite("List Structural Mutation Integration Suite")
struct ListMutationTests {

    @Test("Validate head and tail resetting to nil upon removing the last remaining element")
    func testBoundaryResetOnEmptying() async throws {
        // Сценарий 1: Извлечение единственного элемента с головы списка (popFront)
        let list1 = List<Int, VoidLock>()
        list1.pushBack(42)

        #expect(list1.head != nil)
        #expect(list1.tail != nil)
        #expect(list1.count == 1)

        let _: Int? = list1.popFront()

        #expect(list1.head == nil, "Head pointer must be reset to nil when the list is fully depleted via popFront")
        #expect(list1.tail == nil, "Tail pointer must be reset to nil when the list is fully depleted via popFront")
        #expect(list1.count == 0)

        // Сценарий 2: Извлечение единственного элемента с хвоста списка (popBack)
        let list2 = List<Int, VoidLock>()
        list2.pushBack(24)

        let _: Int? = list2.popBack()

        #expect(list2.head == nil, "Head pointer must be reset to nil when the list is fully depleted via popBack")
        #expect(list2.tail == nil, "Tail pointer must be reset to nil when the list is fully depleted via popBack")
        #expect(list2.count == 0)

        // Сценарий 3: Прямое принудительное удаление элемента через ElementRemover
        let list3 = List<Int, VoidLock>()
        list3.pushBack(7)

        // Ручной захват лока для обхода ограничения Sendable в withReadLock
        list3.lock.readLock()
        let lastElement = list3.head
        list3.lock.unlock()

        if let element = lastElement {
            list3.remove(element)

            #expect(list3.head == nil, "Head pointer must be explicitly nullified when the last standing element is cut out via remove")
            #expect(list3.tail == nil, "Tail pointer must be explicitly nullified when the last standing element is cut out via remove")
            #expect(list3.count == 0)
        }
    }

    @Test("Verify count invariant and element connections under sequential operations")
    func testSequentialMetricsAndConnections() async throws {
        let list = List<Int, VoidLock>()

        // Проверяем начальное состояние
        #expect(list.count == 0)
        #expect(list.head == nil)
        #expect(list.tail == nil)

        // Наполняем последовательно
        list.pushBack(10)
        #expect(list.count == 1)
        #expect(list.head === list.tail)

        list.pushBack(20)
        #expect(list.count == 2)
        #expect(list.head?.next === list.tail)
        #expect(list.tail?.prev === list.head)

        list.pushFront(5)
        #expect(list.count == 3)
        #expect(list.head?.object == 5)
        #expect(list.head?.next?.object == 10)

        // Извлекаем объект с головы и разворачиваем опционал
        let poppedFront: Int? = list.popFront()
        let frontValue = try #require(poppedFront)
        #expect(frontValue == 5)
        #expect(list.count == 2)
        #expect(list.head?.prev == nil, "New head's prev pointer must be safely unlinked")

        // Извлекаем объект с хвоста и разворачиваем опционал
        let poppedBack: Int? = list.popBack()
        let backValue = try #require(poppedBack)
        #expect(backValue == 20)
        #expect(list.count == 1)
        #expect(list.tail?.next == nil, "New tail's next pointer must be safely unlinked")
    }

    @Test("Ensure edge case safety when popping from an empty collection")
    func testOperationsOnEmptyList() async throws {
        let list = List<Int, VoidLock>()

        // Попытки извлечения из пустого списка возвращают явный nil
        let poppedFront: Int? = list.popFront()
        let poppedBack: Int? = list.popBack()

        #expect(poppedFront == nil)
        #expect(poppedBack == nil)
        #expect(list.count == 0, "Count must remain strictly zero when popping from empty containers")
        #expect(list.head == nil)
        #expect(list.tail == nil)
    }

    @Test("Validate internal element unlinking inside intermediate positions via ElementRemover")
    func testIntermediateElementRemoval() async throws {
        let list = List<Int, VoidLock>()
        list.pushBack(100)
        list.pushBack(200)
        list.pushBack(300)

        // Ручной захват лока для безопасного чтения не-Sendable элемента структуры
        list.lock.readLock()
        let middleElement = list.head?.next
        list.lock.unlock()

        let target = try #require(middleElement)
        #expect(target.object == 200)

        // Вырезаем его из середины
        list.remove(target)

        #expect(list.count == 2)
        // Проверяем, что соседи сшились напрямую друг с другом
        #expect(list.head?.next === list.tail, "Head's next must link directly to Tail after middle removal")
        #expect(list.tail?.prev === list.head, "Tail's prev must link directly to Head after middle removal")
        #expect(list.head?.object == 100)
        #expect(list.tail?.object == 300)
    }
}


// MARK: - Functional Test Suite

@Suite("WeakList Storage Lifecycle Validation Suite")
struct ListTests {

    private var list: WeakList<A, OSAllocatedUnfairLock<Void>>
    private var array: [A]?
    private let retain: [A]

    /// Modern replacement for XCTest 'setUp()'.
    /// State is instantiated fresh for each individual test execution.
    init() {
        self.list = WeakList()
        let a2 = A()
        let a3 = A()

        self.array = [A(), A(), a2, a3, A(), A(), A(), A()]
        self.retain = [a2, a3]
    }

    @Test("WeakList: Verification of dynamic weak reference autoreleasing and collection sweeping")
    mutating func testAutoreleasing() throws {
        // Unwrapping optional array securely for local test scope context
        var localArray = try #require(array)

        try autoreleasepool {
            var count = 0
            for object in localArray {
                count += 1
                list <+ object
                #expect(list.count == count)
            }
            #expect(list.count == localArray.count)

            // Validate that all streaming elements exist inside the baseline source matrix
            try list.forEach { object in
                let object = try #require(object)
                #expect(localArray.contains(object))
            }

            // Explicitly release un-retained structural elements inside the memory pool
            localArray.removeAll()
            array = nil
        }

        // Execute manual sweep or iterate to verify only strongly retained objects survive
        var strictlyCount = 0
        list.forEach { _ in strictlyCount += 1 }

        #expect(strictlyCount == retain.count)
        #expect(strictlyCount == list.count)

        var index = 0
        list.forEach { object in
            #expect(retain[index] == object)
            index += 1
        }
    }
}
