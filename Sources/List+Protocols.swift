//
//  List+Protocols.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-07.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Foundation

// ==========================================
// MARK: - Directioning & Targeting
// ==========================================

/// The order in which an iterator visits elements.
public enum ListDirection {
    /// Traverse from the head toward the tail.
    case forward
    /// Traverse from the tail toward the head.
    case backward
}

/// Controls when the value iterator holds the list's read lock.
public enum ListIterationStrategy: Sendable {
    /// Holds the read lock for the entire traversal, including callbacks.
    case lockedHandling

    /// Captures each payload and its successor under the read lock, then releases it before the callback.
    ///
    /// If the list is mutated during traversal, which values are visited and their order are unspecified.
    /// Expired weak payloads are skipped without sweeping their elements.
    case unlockedHandling
}

// ==========================================
// MARK: - List Metrics & Layout Hooks
// ==========================================

/// A container with a head element and forward links.
public protocol HasHead: AnyObject {
    /// The element type reachable from the head.
    associatedtype Element: ForwardConnection

    /// The first element, or `nil` for an empty container.
    var head: Element? { get set }
}

/// A container with a tail element and backward links.
public protocol HasTail: AnyObject {
    /// The element type reachable from the tail.
    associatedtype Element: BackwardConnection

    /// The last element, or `nil` for an empty container.
    var tail: Element? { get set }
}

/// A container that tracks its element count.
public protocol HasCount: AnyObject {
    /// The stored element count.
    var count: Int { get set }
}

/// Receives the element after a list insertion has updated its links and count.
public protocol ListInsertionHooks: AnyObject {
    associatedtype Element

    /// Called while the write lock is held when the operation uses one.
    func listDidInsert(_ element: Element)
}

public extension ListInsertionHooks {
    func listDidInsert(_ element: Element) {}
}

/// Receives the element before a list removal changes its links.
public protocol ListRemovalHooks: AnyObject {
    associatedtype Element

    /// Called while the write lock is held when the operation uses one.
    func listWillRemove(_ element: Element)
}

public extension ListRemovalHooks {
    func listWillRemove(_ element: Element) {}
}

// ==========================================
// MARK: - Core Elements Specification
// ==========================================

/// An element that stores a payload and links in both directions.
public protocol ListElementProtocol: ObjectContainer, BidirectionalConnection {}

/// An element that stores a payload and links to the next element.
public protocol ForwardListElementProtocol: ObjectContainer, ForwardConnection {}

// ==========================================
// MARK: - ObjectContainer
// ==========================================

/// An element that wraps a stored value.
public protocol ObjectContainer: AnyObject {
    /// The payload type.
    associatedtype T: Sendable

    /// The payload stored by the element.
    var object: T { get set }

    /// Creates an element with the supplied payload.
    init(_ object: T)
}

// ==========================================
// MARK: - Connections Topology Specification
// ==========================================

/// An element with a forward link.
public protocol ForwardConnection: AnyObject {
    /// The next element, or `nil` at the end of the chain.
    var next: Self? { get set }
}

/// An element with a backward link.
public protocol BackwardConnection: AnyObject {
    /// The previous element, or `nil` at the start of the chain.
    var prev: Self? { get set }
}

/// An element with both forward and backward links.
public protocol BidirectionalConnection: ForwardConnection, BackwardConnection {}

/// An alias for an element connection that supports both directions.
public typealias ListConnection = BidirectionalConnection
