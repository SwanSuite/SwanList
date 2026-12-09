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

    /// Called after insertion.
    func listDidInsert(_ element: Element)

    /// Called after the element has been unlinked.
    func listDidRemove(_ element: Element)
}

public extension ListMutationObserver {
    func listDidInsert(_ element: Element) {}
    func listDidRemove(_ element: Element) {}
}

/// Retain this subscription to continue receiving key and membership changes.
@_spi(ListObservation)
public final class ListKeyObservation<Element: ListElementProtocol, Value: Equatable & Sendable> {
    private let keyPath: KeyPath<Element.T, Value>
    private let onInsert: (@Sendable (Element, Value) -> Void)?
    private let onRemove: (@Sendable (Element, Value) -> Void)?
    private let onChange: @Sendable (Element, Value, Value) -> Void

    fileprivate init(
        keyPath: KeyPath<Element.T, Value>,
        onInsert: (@Sendable (Element, Value) -> Void)?,
        onRemove: (@Sendable (Element, Value) -> Void)?,
        onChange: @escaping @Sendable (Element, Value, Value) -> Void
    ) {
        self.keyPath = keyPath
        self.onInsert = onInsert
        self.onRemove = onRemove
        self.onChange = onChange
    }

    private struct Snapshot: ListKeySnapshot {
        let subscription: ListKeyObservation
        let element: Element
        let oldValue: Value

        func notifyIfChanged() {
            let newValue = element.object[keyPath: subscription.keyPath]
            if oldValue != newValue {
                subscription.onChange(element, oldValue, newValue)
            }
        }
    }
}

private protocol ListKeySubscription<Element>: AnyObject {
    associatedtype Element
    func snapshot(for element: Element) -> any ListKeySnapshot
    func notify(_ change: ListMembershipChange, element: Element)
}

protocol ListKeySnapshot {
    func notifyIfChanged()
}

extension ListKeyObservation: ListKeySubscription {
    fileprivate func notify(_ change: ListMembershipChange, element: Element) {
        switch change {
        case .inserted:
            onInsert?(element, element.object[keyPath: keyPath])
        case .removed:
            onRemove?(element, element.object[keyPath: keyPath])
        }
    }

    fileprivate func snapshot(for element: Element) -> any ListKeySnapshot {
        Snapshot(subscription: self, element: element, oldValue: element.object[keyPath: keyPath])
    }
}

struct ListObservers {
    var mutationObservers = WeakSet<AnyObject>()
    var keySubscriptions = WeakSet<AnyObject>()
}

extension AbstractList {
    /// Registers an observer for mutation notifications.
    ///
    /// The list holds the observer weakly. Keep a strong reference for as long as you need
    /// notifications. Attaching an equal live observer has no effect. Hashable observers use value
    /// equality. Other observers use object identity. Keep hashing and equality stable
    /// while an observer is registered.
    public final func attachObserver(_ observer: any ListMutationObserver<Element>) {
        observers.withLockUnchecked { _ = $0.mutationObservers.insert(observer) }
    }

    /// Observes key changes made through `modifyValue(of:_:)`, including edits that throw.
    /// The optional membership callbacks receive the inserted or removed element and its key.
    /// All callbacks run under the list's write lock.
    /// Keep the subscription alive. The key getter and callback must avoid reentering the list
    /// or editing its elements.
    @_spi(ListObservation)
    public final func observeKey<Key: Equatable & Sendable>(
        _ keyPath: KeyPath<Element.T, Key>,
        onInsert: (@Sendable (Element, Key) -> Void)? = nil,
        onRemove: (@Sendable (Element, Key) -> Void)? = nil,
        onChange: @escaping @Sendable (Element, Key, Key) -> Void
    ) -> ListKeyObservation<Element, Key> {
        let subscription = ListKeyObservation(
            keyPath: keyPath, onInsert: onInsert, onRemove: onRemove, onChange: onChange
        )
        observers.withLockUnchecked { _ = $0.keySubscriptions.insert(subscription) }
        return subscription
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

    func keySnapshots(for element: Element) -> [any ListKeySnapshot] {
        keySubscriptions().map { $0.snapshot(for: element) }
    }

    private func keySubscriptions() -> [any ListKeySubscription<Element>] {
        observers.withLockUnchecked { storage in
            storage.keySubscriptions.removeDeallocated()
            return storage.keySubscriptions.compactMap { $0 as? any ListKeySubscription<Element> }
        }
    }

    private func observerSnapshot() -> [any ListMutationObserver<Element>] {
        observers.withLockUnchecked { storage in
            storage.mutationObservers.removeDeallocated()
            return storage.mutationObservers.compactMap { $0 as? any ListMutationObserver<Element> }
        }
    }
}

@usableFromInline
enum ListMembershipChange {
    case inserted
    case removed
}

@usableFromInline
protocol ListKeySubscriptionSource<Element> {
    associatedtype Element

    /// Called while holding the list's write lock.
    func notifyKeySubscriptions(_ change: ListMembershipChange, element: Element)
}

extension AbstractList: ListKeySubscriptionSource {
    @usableFromInline
    func notifyKeySubscriptions(_ change: ListMembershipChange, element: Element) {
        for subscription in keySubscriptions() {
            subscription.notify(change, element: element)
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
