//
//  List+Cursor.swift
//  SwanList
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

public extension AbstractList {
    /// Moves the cursor to the head for forward traversal or the tail for backward traversal.
    /// Returns the new current element, or `nil` if the list is empty.
    @discardableResult @inlinable @inline(__always)
    func resetCursor(_ direction: ListDirection = .forward) -> Element? {
        lock.writeLock()
        defer { lock.unlock() }

        switch direction {
        case .forward: cursor = head
        case .backward: cursor = tail
        }
        return cursor
    }

    /// Moves the cursor one element in the selected direction and returns the new current element.
    ///
    /// Moving past an endpoint clears the cursor. Call `resetCursor(_:)` to start another traversal.
    /// If a mutation removes the current element, reset the cursor before continuing.
    @discardableResult @inlinable @inline(__always)
    func moveCursor(_ direction: ListDirection = .forward) -> Element? {
        moveCursor(direction, returningPrevious: false)
    }

    /// Moves forward and returns the new cursor element.
    @discardableResult @inlinable @inline(__always)
    static prefix func ++ (list: AbstractList<Element, Lock>) -> Element? {
        list.moveCursor(.forward)
    }

    /// Moves forward and returns the element the cursor held before the move.
    @discardableResult @inlinable @inline(__always)
    static postfix func ++ (list: AbstractList<Element, Lock>) -> Element? {
        list.moveCursor(.forward, returningPrevious: true)
    }

    /// Moves backward and returns the new cursor element.
    @discardableResult @inlinable @inline(__always)
    static prefix func -- (list: AbstractList<Element, Lock>) -> Element? {
        list.moveCursor(.backward)
    }

    /// Moves backward and returns the element the cursor held before the move.
    @discardableResult @inlinable @inline(__always)
    static postfix func -- (list: AbstractList<Element, Lock>) -> Element? {
        list.moveCursor(.backward, returningPrevious: true)
    }

    /// The payload at the cursor, read under the list's read lock.
    @inlinable @inline(__always)
    var cursorValue: Element.T? {
        lock.readLock()
        defer { lock.unlock() }

        guard let cursor else { return nil }
        return .some(cursor.object)
    }
}

extension AbstractList {
    @usableFromInline @inline(__always)
    func moveCursor(_ direction: ListDirection, returningPrevious: Bool) -> Element? {
        lock.writeLock()
        defer { lock.unlock() }

        let previous = cursor
        switch direction {
        case .forward: cursor = previous?.next
        case .backward: cursor = previous?.prev
        }
        return returningPrevious ? previous : cursor
    }
}
