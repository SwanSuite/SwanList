//
//  Maintainable.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-21.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// Supports collecting elements that need cleanup during traversal.
public protocol Maintainable {
    /// The element type inspected during traversal.
    associatedtype Element: ListElementProtocol

    /// Inspects an element during traversal and returns whether to pass it to the handler.
    /// Use the buffer to queue elements for cleanup.
    @inlinable @inline(__always)
    func maintainance(element: Element, buffer: UnsafeBuffer<Element>) -> Bool
}

public extension Maintainable where Element: Emptiable {

    /// Inspects an element during traversal and returns whether to pass it to the handler.
    /// Use the buffer to queue elements for cleanup.
    @inlinable @inline(__always)
    func maintainance(element: Element, buffer: UnsafeBuffer<Element>) -> Bool {
        if element.isEmpty {
            UnsafeElement(element) +> buffer
            return false
        }
        return true
    }
}

public extension Maintainable where Self: HasRWLock & ElementRemover {
    /// Unlinks the buffered elements under the write lock.
    /// Elements already removed by another operation are skipped.
    func cleanup(buffer: UnsafeBuffer<Element>) {
        var pending: Set<ObjectIdentifier> = []
        var buffered = buffer.head
        while let current = buffered {
            pending.insert(ObjectIdentifier(current.object))
            buffered = current.next
        }
        guard !pending.isEmpty else { return }

        lock.writeLock()
        var removed: [Element] = []
        var cursor = head
        while let current = cursor, !pending.isEmpty {
            cursor = current.next
            if pending.remove(ObjectIdentifier(current)) != nil {
                _remove(current)
                removed.append(current)
            }
        }
        if let counted = self as? any HasCount {
            counted.count -= removed.count
        }
        if let source = self as? any ListKeySubscriptionSource<Element> {
            for element in removed { source.notifyKeySubscriptions(.removed, element: element) }
        }
        lock.unlock()
        for element in removed { listDidRemove(element) }
    }
}
