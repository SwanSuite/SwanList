//
//  List+Sort.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-12-03.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

public extension List {
    /// Stably reorders the existing elements in O(n log n) time.
    ///
    /// The comparator must define a strict weak ordering. It runs under the list's write lock.
    func sort(by areInIncreasingOrder: (Item, Item) -> Bool) {
        lock.writeLock()
        defer { lock.unlock() }

        head = mergeSort(head, by: areInIncreasingOrder)
        var previous: Element?
        var cursor = head
        while let current = cursor {
            current.prev = previous
            previous = current
            cursor = current.next
        }
        tail = previous
    }
}

public extension List where Item: Comparable {
    /// Stably sorts the list in ascending order.
    func sort() {
        sort(by: <)
    }
}

public extension ForwardList {
    /// Stably reorders the existing elements in O(n log n) time.
    ///
    /// The comparator must define a strict weak ordering. It runs under the list's write lock.
    func sort(by areInIncreasingOrder: (I, I) -> Bool) {
        lock.writeLock()
        defer { lock.unlock() }

        head = mergeSort(head, by: areInIncreasingOrder)
    }
}

public extension ForwardList where I: Comparable {
    /// Stably sorts the list in ascending order.
    func sort() {
        sort(by: <)
    }
}

private func mergeSort<Element: ForwardConnection & ObjectContainer>(
    _ head: Element?,
    by areInIncreasingOrder: (Element.T, Element.T) -> Bool
) -> Element? {
    guard let head, head.next != nil else { return head }

    var middle = head
    var cursor = head.next
    while let next = cursor?.next, let nextMiddle = middle.next {
        middle = nextMiddle
        cursor = next.next
    }

    let rightHead = middle.next
    middle.next = nil
    let left = mergeSort(head, by: areInIncreasingOrder)
    let right = mergeSort(rightHead, by: areInIncreasingOrder)
    return merge(left, right, by: areInIncreasingOrder)
}

private func merge<Element: ForwardConnection & ObjectContainer>(
    _ leftHead: Element?,
    _ rightHead: Element?,
    by areInIncreasingOrder: (Element.T, Element.T) -> Bool
) -> Element? {
    var left = leftHead
    var right = rightHead
    var head: Element?
    var tail: Element?

    while let leftElement = left, let rightElement = right {
        let current: Element
        if areInIncreasingOrder(rightElement.object, leftElement.object) {
            current = rightElement
            right = rightElement.next
        } else {
            current = leftElement
            left = leftElement.next
        }

        if let tail {
            tail.next = current
        } else {
            head = current
        }
        tail = current
    }

    let remainder = left ?? right
    guard let tail else { return remainder }
    tail.next = remainder
    return head
}
