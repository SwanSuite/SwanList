//
//  ListIterator.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-09.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// Traverses the values stored in the list.
///
/// The built-in iterators invoke handlers and predicates under the read lock.
/// Avoid calling APIs that lock the same list from inside a handler or predicate.
public protocol ListIterator: ListElementIterator where Element: ObjectContainer {

    /// Follows the specified links and returns the first payload whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element.T) throws -> Bool
    ) rethrows -> Element.T?

    /// Visits every payload by following the specified links from the starting node.
    @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        handler: (Element.T) throws -> Void
    ) rethrows
}

public extension ListIterator {

    /// Follows the specified links and returns the first payload whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element.T) throws -> Bool
    ) rethrows -> Element.T? {
        try forEachElement(start: start, next: next, interruptHandler: { element in
            try interruptHandler(element.object)
        })?.object
    }

    /// Visits every payload by following the specified links from the starting node.
    @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        handler: (Element.T) throws -> Void
    ) rethrows {
        try forEachElement(start: start, next: next, handler: { element in
            try handler(element.object)
        })
    }

}

public extension ListIterator where Self: HasRWLock {
    /// Follows the specified links and returns the first payload whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        interruptHandler: (Element.T) throws -> Bool
    ) rethrows -> Element.T? {
        try forEachElement(start: start, next: next, interruptHandler: { element in
            try interruptHandler(element.object)
        })?.object
    }

    /// Visits every payload by following the specified links from the starting node.
    @inlinable @inline(__always)
    func forEach(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        handler: (Element.T) throws -> Void
    ) rethrows {
        try forEachElement(start: start, next: next, interruptHandler: { element in
            try handler(element.object)
            return false
        })
    }
}

public extension ListIterator where Self: HasHead {

    /// Visits payloads from the head and returns the first whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func forwardIterator(interruptHandler: (Element.T) throws -> Bool) rethrows -> Element.T? {
        try forEach(start: \.head, next: \.next, interruptHandler: interruptHandler)
    }

    /// Visits each payload from the head toward the tail.
    @inlinable @inline(__always)
    func forwardIterator(handler: (Element.T) throws -> Void) rethrows {
        try forEach(start: \.head, next: \.next, handler: handler)
    }
}

public extension ListIterator where Self: HasTail, Element: BackwardConnection {

    /// Visits payloads from the tail and returns the first whose handler returns `true`.
    @discardableResult @inlinable @inline(__always)
    func backwardIterator(interruptHandler: (Element.T) throws -> Bool) rethrows -> Element.T? {
        try forEach(start: \.tail, next: \.prev, interruptHandler: interruptHandler)
    }

    /// Visits each payload from the tail toward the head.
    @inlinable @inline(__always)
    func backwardIterator(handler: (Element.T) throws -> Void) rethrows {
        try forEach(start: \.tail, next: \.prev, handler: handler)
    }
}

// MARK: - Symmetric Composite Interface

public extension ListIterator where Self: HasHead & HasTail, Element: BackwardConnection {

    /// Visits each payload in the selected direction. Defaults to forward order.
    @inlinable @inline(__always)
    func forEach(_ direction: ListDirection = .forward, handler: (Element.T) throws -> Void) rethrows {
        switch direction {
        case .forward: try forwardIterator(handler: handler)
        case .backward: try backwardIterator(handler: handler)
        }
    }

    /// Returns the first payload that matches the predicate in the selected direction.
    @inlinable @inline(__always)
    func first(_ direction: ListDirection = .forward, where predicate: (Element.T) throws -> Bool) rethrows -> Element.T? {
        switch direction {
        case .forward: try forwardIterator(interruptHandler: predicate)
        case .backward: try backwardIterator(interruptHandler: predicate)
        }
    }
}
