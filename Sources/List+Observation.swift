//
//  List+Observation.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-07-18.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

import os
import SwanCore

/// Receives element updates synchronously outside the list's lock.
/// Callbacks from concurrent operations may overlap. Use the list's lock to
/// synchronize access to an element's live payload or links.
public protocol ListMutationObserver<Element>: ListInsertionHooks, ListRemovalHooks, Sendable
where Element: ListElementProtocol {
    // Keep Element inference working for observers using the original callbacks.
    associatedtype Element

    /// Called after insertion and for existing elements on attachment.
    func listDidInsert(_ element: Element)

    /// Called after the element has been unlinked.
    func listDidRemove(_ element: Element)

    /// Called before editing the element's value.
    func listWillUpdate(_ element: Element)

    /// Called after editing the value, including when the edit throws.
    func listDidUpdate(_ element: Element)
}

public extension ListMutationObserver {
    func listDidInsert(_ element: Element) {}
    func listDidRemove(_ element: Element) {}
    func listWillUpdate(_ element: Element) {}
    func listDidUpdate(_ element: Element) {}
}

extension AbstractList {
    /// Registers an observer and reports existing elements as insertions after releasing the read lock.
    ///
    /// The list holds the observer weakly. Keep a strong reference for as long as you need
    /// notifications. Attaching an equal live observer has no effect. Hashable observers use value
    /// equality. Other observers use object identity. Keep hashing and equality stable
    /// while an observer is registered.
    public final func attachObserver(_ observer: any ListMutationObserver<Element>) {
        lock.readLock()
        guard observers.withLockUnchecked({ $0.insert(observer).inserted }) else {
            lock.unlock()
            return
        }

        var elements: [Element] = []
        var element = head
        while let current = element {
            elements.append(current)
            element = current.next
        }
        lock.unlock()
        for element in elements {
            observer.listDidInsert(element)
        }
    }

    public final func listDidInsert(_ element: Element) {
        for observer in observerSnapshot() {
            observer.listDidInsert(element)
        }
    }

    public final func listDidRemove(_ element: Element) {
        for observer in observerSnapshot() {
            observer.listDidRemove(element)
        }
    }

    func withUpdateNotifications(_ element: Element, _ body: () throws -> Void) rethrows {
        let observers = observerSnapshot()
        for observer in observers {
            observer.listWillUpdate(element)
        }
        defer {
            for observer in observers {
                observer.listDidUpdate(element)
            }
        }
        try body()
    }

    private func observerSnapshot() -> [any ListMutationObserver<Element>] {
        observers.withLockUnchecked { storage in
            storage.removeDeallocated()
            return storage.compactMap { $0 as? any ListMutationObserver<Element> }
        }
    }
}

@usableFromInline
protocol ListCursorStorage {
    func clearCursor(removing element: AnyObject)
}

extension AbstractList: ListCursorStorage {
    @usableFromInline
    func clearCursor(removing element: AnyObject) {
        if cursor === element {
            cursor = nil
        }
    }
}
