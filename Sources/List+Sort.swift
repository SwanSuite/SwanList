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

private func mergeSort<Node: ForwardConnection & ObjectContainer>(
    _ head: Node?,
    by areInIncreasingOrder: (Node.T, Node.T) -> Bool
) -> Node? {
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

private func merge<Node: ForwardConnection & ObjectContainer>(
    _ leftHead: Node?,
    _ rightHead: Node?,
    by areInIncreasingOrder: (Node.T, Node.T) -> Bool
) -> Node? {
    var left = leftHead
    var right = rightHead
    var head: Node?
    var tail: Node?

    while let leftNode = left, let rightNode = right {
        let current: Node
        if areInIncreasingOrder(rightNode.object, leftNode.object) {
            current = rightNode
            right = rightNode.next
        } else {
            current = leftNode
            left = leftNode.next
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
