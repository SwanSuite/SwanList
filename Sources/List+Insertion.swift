//
//  List+Insertion.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

public extension AbstractList {
    /// Inserts a new element before the given element.
    /// Returns `nil` if the reference element does not belong to this list.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, before anchor: Element) -> Element? {
        insert(object, adjacentTo: { anchor }, target: .front)
    }

    /// Inserts a new element after the given element.
    /// Returns `nil` if the reference element does not belong to this list.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, after anchor: Element) -> Element? {
        insert(object, adjacentTo: { anchor }, target: .back)
    }

    /// Inserts a new element before the cursor without moving it.
    /// Returns `nil` if the cursor is unset or its element has been removed.
    @discardableResult @inlinable @inline(__always)
    func insertBeforeCursor(_ object: Element.T) -> Element? {
        insert(object, adjacentTo: { cursor }, target: .front)
    }

    /// Inserts a new element after the cursor without moving it.
    /// Returns `nil` if the cursor is unset or its element has been removed.
    @discardableResult @inlinable @inline(__always)
    func insertAfterCursor(_ object: Element.T) -> Element? {
        insert(object, adjacentTo: { cursor }, target: .back)
    }
}

extension AbstractList {
    @usableFromInline @inline(__always)
    func insert(_ object: Element.T, adjacentTo reference: () -> Element?, target: ModifyTarget) -> Element? {
        lock.writeLock()
        defer { lock.unlock() }

        guard let anchor = reference() else { return nil }
        var current = head
        while let node = current, node !== anchor {
            current = node.next
        }
        guard current != nil else { return nil }

        let element = Element(object)
        switch target {
        case .front:
            element.prev = anchor.prev
            element.next = anchor
        case .back:
            element.prev = anchor
            element.next = anchor.next
        }

        if let previous = element.prev {
            previous.next = element
        } else {
            head = element
        }
        if let next = element.next {
            next.prev = element
        } else {
            tail = element
        }
        count += 1
        return element
    }
}
