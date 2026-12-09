//
//  ElementRemover.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-09.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation
import SwanCore

/// A container that can unlink an element by reference.
public protocol ElementRemover: HasHead, HasTail, ListRemovalHooks where Element: BackwardConnection {

    /// Unlinks an element that currently belongs to this container.
    /// The caller must pass an element that is still linked to this container.
    @inlinable @inline(__always)
    func remove(_ element: Element)
}

public extension ElementRemover where Self: HasRWLock & HasCount {

    /// Unlinks an element that currently belongs to this container.
    /// The caller must pass an element that is still linked to this container.
    @inlinable @inline(__always)
    func remove(_ element: Element) {
        lock.writeLock()
        _remove(element)
        count -= 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.removed, element: element)
        lock.unlock()
        listDidRemove(element)
    }

    /// Unlinks the specified elements under one write lock.
    /// The caller must pass distinct elements that are still linked to this container.
    @inlinable @inline(__always)
    func remove(_ elements: [Element]) {
        lock.writeLock()
        for element in elements { _remove(element) }
        count -= elements.count
        if let source = self as? any ListKeySubscriptionSource<Element> {
            for element in elements { source.notifyKeySubscriptions(.removed, element: element) }
        }
        lock.unlock()
        for element in elements { listDidRemove(element) }
    }
}

extension ElementRemover {
    /// Unlinks an element already in the container. Call while holding the write lock.
    @inlinable @inline(__always)
    func _remove(_ element: Element) {
        (self as? any ListCursorStorage)?.clearCursor(removing: element)
        if let prev = element.prev {
            prev.next = element.next
        } else {
            assert(element === head)
            head = element.next
        }

        if let next = element.next {
            next.prev = element.prev
        } else {
            assert(element === tail)
            tail = element.prev
        }

        element.next = nil
        element.prev = nil
    }
}
