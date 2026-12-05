//
//  List+Sugar.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-08.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation

// ==========================================
// MARK: - Precedence Groups & Operators
// ==========================================

/// Precedence for chained tail insertions.
precedencegroup TailAppendPrecedence {
    associativity: left
    higherThan: AssignmentPrecedence
}

/// Appends an element or value to the right end of a list.
infix operator <+: TailAppendPrecedence

/// Precedence for chained head insertions.
precedencegroup HeadPushPrecedence {
    associativity: right
    higherThan: AssignmentPrecedence
}

/// Prepends an element or value to the list on its right.
infix operator +>: HeadPushPrecedence

/// Removes the tail element or value.
postfix operator ^
/// Removes the head element or value.
prefix operator ^

/// Moves the cursor forward and returns the new element.
prefix operator ++
/// Moves the cursor forward and returns the previous element.
postfix operator ++

/// Moves the cursor backward and returns the new element.
prefix operator --
/// Moves the cursor backward and returns the previous element.
postfix operator --

/// The end of the list affected by a mutation.
public enum ModifyTarget {
    /// Use the head of the list.
    case front
    /// Use the tail of the list.
    case back
}

// ==========================================
// MARK: - Dynamic Targeting Extensions
// ==========================================

public extension FrontAppendable where Self: BackAppendable {

    /// Inserts an unlinked element at the requested end and returns the list.
    @discardableResult @inlinable @inline(__always)
    func push(_ element: Element, target: ModifyTarget = .front) -> Self {
        switch target {
        case .front: pushFront(element)
        case .back: pushBack(element)
        }
    }
}

public extension FrontAppendable where Self: BackAppendable, Element: ObjectContainer {

    /// Wraps a value in a new element and inserts it at the requested end.
    @discardableResult @inlinable @inline(__always)
    func push(_ object: Element.T, target: ModifyTarget = .front) -> Self {
        switch target {
        case .front: pushFront(object)
        case .back: pushBack(object)
        }
    }
}

public extension FrontRemovable where Self: BackRemovable {

    /// Removes and returns the element at the requested end, if any.
    @discardableResult @inlinable @inline(__always)
    func pop(_ target: ModifyTarget = .front) -> Element? {
        switch target {
        case .front: popFront()
        case .back: popBack()
        }
    }
}

public extension FrontRemovable where Self: BackRemovable, Element: ObjectContainer {

    /// Removes the element at the requested end and returns its payload, if any.
    @discardableResult @inlinable @inline(__always)
    func pop(_ target: ModifyTarget = .front) -> Element.T? {
        switch target {
        case .front: popFront()
        case .back: popBack()
        }
    }
}
