//
//  ListIterator+compactMap.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-12-02.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

public extension ListIterator {
    /// Collects values along the specified links, omitting `nil` transform results.
    ///
    /// The built-in iterators call the transform under the read lock. Process the returned array
    /// after the call returns. If the results are references, the array holds those same references.
    func compactMap<Value>(
        start: KeyPath<Self, Element?>,
        next: KeyPath<Element, Element?>,
        transform: (Element.T) throws -> Value?
    ) rethrows -> [Value] {
        var values: [Value] = []
        try forEach(start: start, next: next, handler: { element in
            if let value = try transform(element) {
                values.append(value)
            }
        })
        return values
    }
}

public extension ListIterator where Self: HasHead {
    /// Collects transformed values from head to tail, omitting `nil` results.
    func compactMap<Value>(_ transform: (Element.T) throws -> Value?) rethrows -> [Value] {
        try compactMap(start: \.head, next: \.next, transform: transform)
    }

    /// Collects all values from head to tail.
    func compactMap() -> [Element.T] {
        compactMap { .some($0) }
    }
}

public extension ListIterator where Self: HasHead & HasTail {
    /// Collects transformed values in the requested direction, omitting `nil` results.
    func compactMap<Value>(
        _ direction: ListDirection,
        _ transform: (Element.T) throws -> Value?
    ) rethrows -> [Value] {
        switch direction {
        case .forward: try compactMap(transform)
        case .backward: try compactMap(start: \.tail, next: \.prev, transform: transform)
        }
    }

    /// Collects all values in the requested direction.
    func compactMap(_ direction: ListDirection) -> [Element.T] {
        compactMap(direction) { .some($0) }
    }
}
