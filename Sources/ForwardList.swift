//
//  ForwardList.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-08-20.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// A singly linked element that stores its payload strongly.
public final class ForwardListElement<I>: ForwardListElementProtocol {
    /// The stored payload type.
    public typealias T = I

    /// The value stored by this element.
    public var object: T

    /// The next element, or `nil` at the end of the chain.
    public var next: ForwardListElement?

    /// Creates an unlinked element with the supplied payload.
    required public init(_ object: T) {
        self.object = object
    }
}

/// A singly linked list with front insertion and forward traversal.
///
/// Use its lock to coordinate direct access to the head and count with built-in operations.
public final class ForwardList<I: Sendable, Lock: RWLocking>: HasRWLock, HasCount, FrontAppendable {
    /// The singly linked element type.
    public typealias Element = ForwardListElement<I>

    /// Creates an empty container.
    public init() {}

    /// The first element, or `nil` when the container is empty.
    public var head: ForwardListElement<I>?

    /// The stored element count.
    public var count: Int = 0

    /// The lock used by the list's built-in operations.
    public let lock = Lock()

    deinit {
        while let next = head?.next {
            head?.next = nil
            head = next
        }
    }
}

extension ForwardList: ListIterator {}

/// A singly linked element used by an unsynchronized buffer.
public final class UnsafeElement<T>: ForwardConnection {

    /// The value stored by this element.
    public var object: T

    /// The next element, or `nil` at the end of the chain.
    public var next: UnsafeElement<T>?

    /// Creates an unlinked element with the supplied payload.
    required public init(_ object: T) {
        self.object = object
    }
}

/// A singly linked buffer with no internal synchronization.
///
/// Keep the buffer confined to one context or synchronize access externally.
public final class UnsafeBuffer<I>: FrontAppendable {

    /// The buffer's singly linked element type.
    public typealias Element = UnsafeElement<I>

    /// Creates an empty container.
    public init() {}

    /// The first element, or `nil` when the container is empty.
    public var head: Element?

    deinit {
        while let next = head?.next {
            head?.next = nil
            head = next
        }
    }
}
