//
//  List+filtered.swift
//  SwanList
//
//  Created by Stanislav Pletnev on 2026-12-02.
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

public extension List {

    /// Builds a new list with the matching values in their original order.
    ///
    /// The predicate runs under the source list's read lock. The result has its own elements
    /// and preserves the same object references for reference-type values.
    func filtered(where predicate: (Item) throws -> Bool) rethrows -> Self {
        let result = Self.init()
        try forEach { item in
            if try predicate(item) {
                result += item
            }
        }
        return result
    }
}

public extension WeakList where Item: Sendable {
    /// Builds a new weak list with the matching live objects in their original order.
    ///
    /// The predicate runs under the source list's read lock. The result uses its own elements
    /// and holds the objects weakly.
    func filtered(where predicate: (Item) throws -> Bool) rethrows -> Self {
        let result = Self.init()
        try forEach { item in
            if let item, try predicate(item) {
                result += item
            }
        }
        return result
    }
}
