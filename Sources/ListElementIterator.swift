//
//  ListElementIterator.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-09.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation
import SwanCore

/// Traverses the list's elements.
///
/// The built-in iterators hold the read lock throughout traversal, including during callbacks.
/// Keep callbacks short and avoid mutating elements or calling APIs that lock the same list.
public protocol ListElementIterator {
    /// The element type visited by the iterator.
    associatedtype Element

    /// Follows the specified links and returns the first element whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEachElement(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element) throws -> Bool
    ) rethrows -> Element?
}

public extension ListElementIterator {

    /// Visits every element by following the specified links from the starting element.
    @inlinable @inline(__always)
    func forEachElement(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        handler: (Element) throws -> Void
    ) rethrows {
        try forEachElement(start: start, next: next, interruptHandler: { element in
            try handler(element)
            return false
        })
    }
}

// MARK: - implementation

public extension ListElementIterator where Self: HasRWLock {

    /// Follows the specified links and returns the first element whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEachElement(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element) throws -> Bool
    ) rethrows -> Element? {
        lock.readLock()
        defer {
            lock.unlock()
        }
        var cursor = self[keyPath: start]
        while let current = cursor {
            cursor = current[keyPath: next]
            if try interruptHandler(current) {
                return current
            }
        }
        return nil
    }
}

public extension ListElementIterator where Self: Sendable & HasRWLock & ElementRemover & Maintainable, Element: Emptiable {

    /// Follows the specified links and returns the first element whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEachElement(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element) throws -> Bool
    ) rethrows -> Element? {
        lock.readLock()
        let buffer = UnsafeBuffer<Element>()
        var cursor = self[keyPath: start]

        defer {
            lock.unlock()
            if buffer.head != nil {
                cleanup(buffer: buffer)
            }
        }

        while let current = cursor {
            let next = current[keyPath: next]
            guard maintainance(element: current, buffer: buffer) else {
                cursor = next
                continue
            }
            if try interruptHandler(current) {
                return current
            }
            cursor = next
        }

        return nil
    }
}

// MARK: - Specialized Topology Anchors

public extension ListElementIterator where Self: HasHead {

    /// Visits elements from the head and returns the first whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forwardElementIterator(interruptHandler: (Element) throws -> Bool) rethrows -> Element? {
        try forEachElement(start: \.head, next: \.next, interruptHandler: interruptHandler)
    }

    /// Visits each element from the head toward the tail.
    @inlinable @inline(__always)
    func forwardElementIterator(handler: (Element) throws -> Void) rethrows {
        try forEachElement(start: \.head, next: \.next, handler: handler)
    }
}

public extension ListElementIterator where Self: HasTail, Element: BackwardConnection {

    /// Visits elements from the tail and returns the first whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func backwardElementIterator(interruptHandler: (Element) throws -> Bool) rethrows -> Element? {
        try forEachElement(start: \.tail, next: \.prev, interruptHandler: interruptHandler)
    }

    /// Visits each element from the tail toward the head.
    @inlinable @inline(__always)
    func backwardElementIterator(handler: (Element) throws -> Void) rethrows {
        try forEachElement(start: \.tail, next: \.prev, handler: handler)
    }
}

// MARK: - Symmetric Composite Interface

public extension ListElementIterator where Self: HasHead & HasTail, Element: BackwardConnection {

    /// Visits every element in the selected direction. Defaults to forward order.
    @inlinable @inline(__always)
    func forEachElement(_ direction: ListDirection = .forward, handler: (Element) throws -> Void) rethrows {
        switch direction {
        case .forward: try forwardElementIterator(handler: handler)
        case .backward: try backwardElementIterator(handler: handler)
        }
    }

    /// Returns the first element that matches the predicate in the selected direction.
    @inlinable @inline(__always)
    func firstElement(_ direction: ListDirection = .forward, where predicate: (Element) throws -> Bool) rethrows -> Element? {
        switch direction {
        case .forward: try forwardElementIterator(interruptHandler: predicate)
        case .backward: try backwardElementIterator(interruptHandler: predicate)
        }
    }
}
