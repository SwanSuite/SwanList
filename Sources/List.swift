//
//  List.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-07-18.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

import Foundation
import os
import SwanCore

// ==========================================
// MARK: - RetainList Layout
// ==========================================

/// A doubly linked element that stores its payload strongly.
public final class ListElement<I>: ListElementProtocol {
    /// The stored payload type.
    public typealias T = I

    /// The value stored by this element.
    public var object: T

    /// The next element, or `nil` at the tail.
    public var next: ListElement?
    /// The previous element, or `nil` at the head.
    public var prev: ListElement?

    /// Creates an unlinked element with the supplied payload.
    required public init(_ object: T) {
        self.object = object
    }
}

/// A doubly linked list that stores values strongly.
public final class List<Item: Sendable, Lock: RWLocking>: AbstractList<ListElement<Item>, Lock>, @unchecked Sendable {
    /// The strongly retaining element type.
    public typealias Element = ListElement<Item>
}

extension List: FrontModifiable, BackModifiable, ListIterator {}

// ==========================================
// MARK: - WeakList Layout
// ==========================================

/// A doubly linked list that holds its objects weakly.
public final class WeakList<Item: AnyObject, Lock: RWLocking>: AbstractList<WeakListElement<Item>, Lock>, @unchecked Sendable {
    /// The weakly retaining element type.
    public typealias Element = WeakListElement<Item>
}

/// A doubly linked element that holds its payload weakly.
public final class WeakListElement<I: AnyObject & Sendable>: ListElementProtocol {
    /// The weak payload type. It becomes `nil` when the object is deallocated.
    public typealias T = Optional<I>

    /// The referenced object, or `nil` after deallocation.
    public weak var object: T

    /// The next element, or `nil` at the tail.
    public var next: WeakListElement?
    /// The previous element, or `nil` at the head.
    public var prev: WeakListElement?

    /// Creates an unlinked element with the supplied payload.
    required public init(_ object: T) {
        self.object = object
    }
}

extension WeakListElement: Emptiable {

    /// Whether the element no longer has a live payload.
    public var isEmpty: Bool { object == nil }
}

extension WeakList: FrontModifiable, BackModifiable, ListIterator, Maintainable {}

// ==========================================
// MARK: - AbstractList Base
// ==========================================

/// Receives element updates synchronously under the list's lock.
/// Initial insertions are reported under the read lock, and mutations under the write lock.
///
/// Keep callbacks short and avoid calling back into the list or editing elements.
public protocol ListMutationObserver<Element>: AnyObject, Sendable {
    associatedtype Element: ListElementProtocol

    /// Called after insertion or a value edit, and for existing elements on attachment.
    func didInsert(_ element: Element)

    /// Called before removal or a value edit.
    func willRemove(_ element: Element)
}

/// Base storage for a doubly linked list.
///
/// Direct access to links, endpoints, and the count bypasses the list's locking operations.
/// Use the list's lock to coordinate direct access with concurrent operations.
open class AbstractList<Element: ListElementProtocol, Lock: RWLocking>: @unchecked Sendable, ElementRemover, ListInsertionHooks, HasRWLock, HasCount {
    
    /// Creates an empty list.
    public init() {}

    /// The first element, or `nil` when the list is empty.
    public var head: Element?

    /// The last element, or `nil` when the list is empty.
    public var tail: Element?

    /// The shared current element. Use the cursor methods to coordinate changes with the list's lock.
    public var cursor: Element?

    /// The stored element count.
    public var count: Int = 0

    /// The lock used by the list's built-in operations.
    public let lock = Lock()

    // Only Sendable observers enter the set, and all access stays under this lock.
    private let observers = OSAllocatedUnfairLock(
        uncheckedState: WeakSet<AnyObject>()
    )

    /// Registers an observer and reports existing elements as insertions under the read lock.
    ///
    /// The list holds the observer weakly. Keep a strong reference for as long as you need
    /// notifications. Attaching an equal live observer has no effect. Hashable observers use value
    /// equality. Other observers use object identity. Keep hashing and equality stable
    /// while an observer is registered.
    public final func attachObserver(_ observer: any ListMutationObserver<Element>) {
        lock.readLock()
        defer { lock.unlock() }

        guard observers.withLockUnchecked({ $0.insert(observer).inserted }) else { return }

        var element = head
        while let current = element {
            observer.didInsert(current)
            element = current.next
        }
    }

    private func observerSnapshot() -> [any ListMutationObserver<Element>] {
        observers.withLockUnchecked { storage in
            storage.removeDeallocated()
            return storage.compactMap { $0 as? any ListMutationObserver<Element> }
        }
    }

    public final func listDidInsert(_ element: Element) {
        for observer in observerSnapshot() {
            observer.didInsert(element)
        }
    }

    public final func listWillRemove(_ element: Element) {
        if cursor === element {
            cursor = nil
        }
        notifyWillRemove(element)
    }

    private func notifyWillRemove(_ element: Element) {
        for observer in observerSnapshot() {
            observer.willRemove(element)
        }
    }

    /// Changes a linked element's value, notifying observers before and after the edit.
    /// The caller must pass an element that belongs to this list and must not reenter it.
    public final func modifyValue(of element: Element, _ body: (inout Element.T) throws -> Void) rethrows {
        lock.writeLock()
        defer { lock.unlock() }
        notifyWillRemove(element)
        defer { listDidInsert(element) }
        try body(&element.object)
    }

    deinit {
        cursor = head
        tail = nil
        head = nil
        while let next = cursor?.next {
            next.prev = nil
            cursor?.next = nil
            cursor = next
        }
    }
}
