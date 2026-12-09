//
//  List+Insertion.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// Controls whether insertion checks that the reference element belongs to the list.
public enum ListInsertionStrategy: Sendable {
    /// Checks membership under the write lock in O(n).
    case checked

    /// Updates links in O(1). The reference element must already belong to this list.
    case assumingMembership
}

public extension AbstractList {
    /// Inserts before the given element, or returns nil if it does not belong to this list.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, before anchor: Element) -> Element? {
        insert(object, before: anchor, strategy: .checked)
    }

    /// Inserts before the given element using the selected membership strategy.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, before anchor: Element, strategy: ListInsertionStrategy) -> Element? {
        insert(object, adjacentTo: { anchor }, target: .front, strategy: strategy)
    }

    /// Inserts after the given element, or returns nil if it does not belong to this list.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, after anchor: Element) -> Element? {
        insert(object, after: anchor, strategy: .checked)
    }

    /// Inserts after the given element using the selected membership strategy.
    @discardableResult @inlinable @inline(__always)
    func insert(_ object: Element.T, after anchor: Element, strategy: ListInsertionStrategy) -> Element? {
        insert(object, adjacentTo: { anchor }, target: .back, strategy: strategy)
    }

    /// Inserts before the cursor, or returns nil if its element is absent from the list.
    @discardableResult @inlinable @inline(__always)
    func insertBeforeCursor(_ object: Element.T) -> Element? {
        insertBeforeCursor(object, strategy: .checked)
    }

    /// Inserts before the cursor using the selected strategy. Returns nil for an unset cursor.
    @discardableResult @inlinable @inline(__always)
    func insertBeforeCursor(_ object: Element.T, strategy: ListInsertionStrategy) -> Element? {
        insert(object, adjacentTo: { cursor }, target: .front, strategy: strategy)
    }

    /// Inserts after the cursor, or returns nil if its element is absent from the list.
    @discardableResult @inlinable @inline(__always)
    func insertAfterCursor(_ object: Element.T) -> Element? {
        insertAfterCursor(object, strategy: .checked)
    }

    /// Inserts after the cursor using the selected strategy. Returns nil for an unset cursor.
    @discardableResult @inlinable @inline(__always)
    func insertAfterCursor(_ object: Element.T, strategy: ListInsertionStrategy) -> Element? {
        insert(object, adjacentTo: { cursor }, target: .back, strategy: strategy)
    }
}

extension AbstractList {
    @usableFromInline @inline(__always)
    func insert(
        _ object: Element.T, adjacentTo reference: () -> Element?,
        target: ModifyTarget, strategy: ListInsertionStrategy
    ) -> Element? {
        lock.writeLock()
        guard let anchor = reference() else {
            lock.unlock()
            return nil
        }
        if case .checked = strategy {
            var current = head
            while let element = current, element !== anchor {
                current = element.next
            }
            guard current != nil else {
                lock.unlock()
                return nil
            }
        }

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
        notifyKeySubscriptions(.inserted, element: element)
        lock.unlock()
        listDidInsert(element)
        return element
    }
}
