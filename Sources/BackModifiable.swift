//
//  BackModifiable.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-08.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation
import SwanCore

// ==========================================
// MARK: - BackModifiable Composition
// ==========================================

/// A container that supports insertion and removal at the tail.
public typealias BackModifiable = BackAppendable & BackRemovable

// ==========================================
// MARK: - BackAppendable Specification
// ==========================================

/// A container that can insert elements at the tail.
public protocol BackAppendable: HasTail, ListInsertionHooks {
    /// The element type accepted for insertion.
    associatedtype Element

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ element: Element) -> Self
}

public extension BackAppendable {

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushTail(_ element: Element) -> Self { pushBack(element) }

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func add(_ element: Element) -> Self { pushBack(element) }

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func append(_ element: Element) -> Self { pushBack(element) }

    /// Appends an unlinked element to the list on the left.
    @discardableResult @inlinable @inline(__always)
    static func <+ (list: Self, element: Element) -> Self { list.pushBack(element) }

    /// Appends an unlinked element to the list on the left.
    @discardableResult @inlinable @inline(__always)
    static func += (list: Self, element: Element) -> Self { list.pushBack(element) }
}

public extension BackAppendable where Element: ObjectContainer {

    /// Wraps the value in a new tail element and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ object: Element.T) -> Self { pushBack(Element(object)) }

    /// Wraps the value in a new tail element and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushTail(_ object: Element.T) -> Self { pushBack(object) }

    /// Appends a value to the list on the left.
    @discardableResult @inlinable @inline(__always)
    static func <+ (list: Self, object: Element.T) -> Self { list.pushBack(object) }

    /// Appends a value to the list on the left.
    @discardableResult @inlinable @inline(__always)
    static func += (list: Self, object: Element.T) -> Self { list.pushBack(object) }
}

public extension BackAppendable where Self: HasRWLock & HasHead & HasCount {

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ element: Element) -> Self {
        lock.writeLock()
        if head == nil {
            head = element
        }
        element.prev = tail
        tail?.next = element
        tail = element
        count += 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.inserted, element: element)
        lock.unlock()
        listDidInsert(element)
        return self
    }
}

public extension BackAppendable where Self: HasRWLock & HasCount {

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ element: Element) -> Self {
        lock.writeLock()
        element.prev = tail
        tail = element
        count += 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.inserted, element: element)
        lock.unlock()
        listDidInsert(element)
        return self
    }
}

public extension BackAppendable where Self: HasCount {

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ element: Element) -> Self {
        element.prev = tail
        tail = element
        count += 1
        listDidInsert(element)
        return self
    }
}

public extension BackAppendable {

    /// Inserts an unlinked element at the tail and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushBack(_ element: Element) -> Self {
        element.prev = tail
        tail = element
        listDidInsert(element)
        return self
    }
}

// ==========================================
// MARK: - BackRemovable Specification
// ==========================================

/// A container that can remove its tail element.
public protocol BackRemovable: HasTail, ListRemovalHooks where Element: ForwardConnection {

    /// Removes and returns the tail element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func popBack() -> Element?
}

public extension BackRemovable {

    /// Removes and returns the tail element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func popTail() -> Element? { popBack() }

    /// Removes and returns the tail element, if any.
    @discardableResult @inlinable @inline(__always)
    static postfix func ^ (list: Self) -> Element? { list.popBack() }
}

public extension BackRemovable where Element: ObjectContainer {

    /// Removes the tail element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    func popBack() -> Element.T? { popBack()?.object }

    /// Removes the tail element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    func popTail() -> Element.T? { popBack() }

    /// Removes the tail element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    static postfix func ^ (list: Self) -> Element.T? { list.popBack() }
}

public extension BackRemovable where Self: HasRWLock & HasHead & HasCount, Element: BidirectionalConnection {

    /// Removes and returns the tail element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func popBack() -> Element? {
        lock.writeLock()
        guard let element = tail else {
            lock.unlock()
            return nil
        }
        (self as? any ListCursorStorage)?.clearCursor(removing: element)
        tail = element.prev
        if tail == nil { head = nil }
        tail?.next = nil
        element.prev = nil
        assert(count > 0)
        count -= 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.removed, element: element)
        lock.unlock()
        listDidRemove(element)
        return element
    }
}
