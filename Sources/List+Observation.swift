//
//  List+Observation.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-07-18.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

import os
import SwanCore

/// Receives element updates synchronously under the list's lock.
/// Initial insertions are reported under the read lock, and mutations under the write lock.
///
/// Keep callbacks short and avoid calling back into the list or editing elements.
public protocol ListMutationObserver<Element>: ListInsertionHooks, ListRemovalHooks, Sendable
where Element: ListElementProtocol {
    // Keep Element inference working for observers using the original callbacks.
    associatedtype Element

    /// Called after insertion and for existing elements on attachment.
    func listDidInsert(_ element: Element)

    /// Called before removal.
    func listWillRemove(_ element: Element)

    /// Called before editing the element's value.
    func listWillUpdate(_ element: Element)

    /// Called after editing the value, including when the edit throws.
    func listDidUpdate(_ element: Element)
}

public extension ListMutationObserver {
    func listDidInsert(_ element: Element) {}
    func listWillRemove(_ element: Element) {}
    func listWillUpdate(_ element: Element) {}
    func listDidUpdate(_ element: Element) {}
}

extension AbstractList {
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
            observer.listDidInsert(current)
            element = current.next
        }
    }

    public final func listDidInsert(_ element: Element) {
        for observer in observerSnapshot() {
            observer.listDidInsert(element)
        }
    }

    public final func listWillRemove(_ element: Element) {
        if cursor === element {
            cursor = nil
        }
        notifyWillRemove(element)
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

    private func notifyWillRemove(_ element: Element) {
        for observer in observerSnapshot() {
            observer.listWillRemove(element)
        }
    }

    private func observerSnapshot() -> [any ListMutationObserver<Element>] {
        observers.withLockUnchecked { storage in
            storage.removeDeallocated()
            return storage.compactMap { $0 as? any ListMutationObserver<Element> }
        }
    }
}
