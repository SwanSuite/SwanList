//
//  FrontModifiable.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-08.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

// ==========================================
// MARK: - FrontModifiable Composition
// ==========================================

/// A container that supports insertion and removal at the head.
public typealias FrontModifiable = FrontAppendable & FrontRemovable

// ==========================================
// MARK: - FrontAppendable Specification
// ==========================================

/// A container that can insert elements at the head.
public protocol FrontAppendable: HasHead, ListInsertionHooks {
    /// The element type accepted for insertion.
    associatedtype Element

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ element: Element) -> Self
}

public extension FrontAppendable {

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func push(_ object: Element) -> Self { pushFront(object) }

    /// Prepends an unlinked element to the list on the right.
    @discardableResult @inlinable @inline(__always)
    static func +> (element: Element, list: Self) -> Self { list.pushFront(element) }

    /// Prepends an unlinked element to the list on the right.
    @discardableResult @inlinable @inline(__always)
    static func += (element: Element, list: Self) -> Self { list.pushFront(element) }
}

public extension FrontAppendable where Element: ObjectContainer {

    /// Wraps the value in a new head element and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ object: Element.T) -> Self { pushFront(Element(object)) }

    /// Wraps the value in a new head element and returns the container.
    @discardableResult @inlinable @inline(__always)
    func push(_ object: Element.T) -> Self { pushFront(object) }

    /// Prepends a value to the list on the right.
    @discardableResult @inlinable @inline(__always)
    static func +> (object: Element.T, list: Self) -> Self { list.pushFront(object) }

    /// Prepends a value to the list on the right.
    @discardableResult @inlinable @inline(__always)
    static func += (object: Element.T, list: Self) -> Self { list.pushFront(object) }
}

public extension FrontAppendable where Self: HasRWLock & HasTail & HasCount {

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ element: Element) -> Self {
        lock.writeLock()
        if tail == nil {
            tail = element
        }
        element.next = head
        head?.prev = element
        head = element
        count += 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.inserted, element: element)
        lock.unlock()
        listDidInsert(element)
        return self
    }
}

public extension FrontAppendable where Self: HasRWLock & HasCount {

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ element: Element) -> Self {
        lock.writeLock()
        element.next = head
        head = element
        count += 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.inserted, element: element)
        lock.unlock()
        listDidInsert(element)
        return self
    }
}

public extension FrontAppendable where Self: HasCount {

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ element: Element) -> Self {
        element.next = head
        head = element
        count += 1
        listDidInsert(element)
        return self
    }
}

public extension FrontAppendable {

    /// Inserts an unlinked element at the head and returns the container.
    @discardableResult @inlinable @inline(__always)
    func pushFront(_ element: Element) -> Self {
        element.next = head
        head = element
        listDidInsert(element)
        return self
    }
}

// ==========================================
// MARK: - FrontRemovable Specification
// ==========================================

/// A container that can remove its head element.
public protocol FrontRemovable: HasHead, ListRemovalHooks where Element: ForwardConnection {

    /// Removes and returns the head element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func popFront() -> Element?
}

public extension FrontRemovable {

    /// Removes and returns the head element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func pop() -> Element? { popFront() }

    /// Removes and returns the head element, if any.
    @discardableResult @inlinable @inline(__always)
    static prefix func ^ (list: Self) -> Element? { list.popFront() }
}

public extension FrontRemovable where Element: ObjectContainer {

    /// Removes the head element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    func popFront() -> Element.T? { popFront()?.object }

    /// Removes the head element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    func pop() -> Element.T? { popFront() }

    /// Removes the head element and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    static prefix func ^ (list: Self) -> Element.T? { list.popFront() }
}

public extension FrontRemovable where Self: HasRWLock & HasTail & HasCount, Element: BidirectionalConnection {

    /// Removes and returns the head element, or `nil` when the container is empty.
    @discardableResult @inlinable @inline(__always)
    func popFront() -> Element? {
        lock.writeLock()
        guard let element = head else {
            lock.unlock()
            return nil
        }
        (self as? any ListCursorStorage)?.clearCursor(removing: element)
        head = element.next
        if head == nil { tail = nil }
        head?.prev = nil
        element.next = nil
        assert(count > 0)
        count -= 1
        (self as? any ListKeySubscriptionSource<Element>)?.notifyKeySubscriptions(.removed, element: element)
        lock.unlock()
        listDidRemove(element)
        return element
    }
}
