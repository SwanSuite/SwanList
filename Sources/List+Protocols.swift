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

/// The order in which an iterator visits nodes.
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
    /// Expired weak payloads are skipped without sweeping their nodes.
    case unlockedHandling
}

// ==========================================
// MARK: - List Metrics & Layout Hooks
// ==========================================

/// A container with a head node and forward links.
public protocol HasHead: AnyObject {
    /// The node type reachable from the head.
    associatedtype Element: ForwardConnection

    /// The first node, or `nil` for an empty container.
    var head: Element? { get set }
}

/// A container with a tail node and backward links.
public protocol HasTail: AnyObject {
    /// The node type reachable from the tail.
    associatedtype Element: BackwardConnection

    /// The last node, or `nil` for an empty container.
    var tail: Element? { get set }
}

/// A container that tracks its node count.
public protocol HasCount: AnyObject {
    /// The stored node count.
    var count: Int { get set }
}

// ==========================================
// MARK: - Core Elements Specification
// ==========================================

/// A node that stores a payload and links in both directions.
public protocol ListElementProtocol: ObjectContainer, BidirectionalConnection {}

/// A node that stores a payload and links to the next node.
public protocol ForwardListElementProtocol: ObjectContainer, ForwardConnection {}

// ==========================================
// MARK: - ObjectContainer
// ==========================================

/// A node that wraps a stored value.
public protocol ObjectContainer: AnyObject {
    /// The payload type.
    associatedtype T: Sendable

    /// The payload stored by the node.
    var object: T { get set }

    /// Creates a node with the supplied payload.
    init(_ object: T)
}

// ==========================================
// MARK: - Connections Topology Specification
// ==========================================

/// A node with a forward link.
public protocol ForwardConnection: AnyObject {
    /// The next node, or `nil` at the end of the chain.
    var next: Self? { get set }
}

/// A node with a backward link.
public protocol BackwardConnection: AnyObject {
    /// The previous node, or `nil` at the start of the chain.
    var prev: Self? { get set }
}

/// A node with both forward and backward links.
public protocol BidirectionalConnection: ForwardConnection, BackwardConnection {}

/// An alias for a node connection that supports both directions.
public typealias ListConnection = BidirectionalConnection
