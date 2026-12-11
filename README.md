# SwanList

[![Swift 6](https://img.shields.io/badge/Swift-6-F49124.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
[![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS_%7C_watchOS-52B1F4.svg)](#requirements)
![Repository Size](https://img.shields.io/github/repo-size/SwanSuite/SwanList?color=lightgray)
[![GitHub release](https://img.shields.io/github/v/release/SwanSuite/SwanList?color=52B1F4)](https://github.com/SwanSuite/SwanList/releases)

[![Русский](https://img.shields.io/badge/Language-%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-52B1F4.svg)](README.ru.md)

## Requirements

Swift 6.0 or later. The package uses SwanCore for its locking protocols and implementations.

| Platform | Minimum version |
| --- | ---: |
| iOS | 16 |
| macOS | 13 |
| tvOS | 16 |
| watchOS | 9 |

## Installation

Add the package dependency and link the `SwanList` product to your target.

```swift
.package(url: "https://github.com/SwanSuite/SwanList", from: "1.2.0")
```

## Overview

`List<T, Lock>` is a doubly linked list in SwanList. It supports **O(1)** mutations at either end and holds the read lock for the duration of a traversal.

---

## The L-Shape Mnemonics (Data Flow Geography)

To reconcile the vertical nature of a **Stack** (LIFO) and the horizontal nature of a **Queue** (FIFO) within a single unified data structure, this framework introduces the geometric **L-Shape Metaphor**. 

The letter **L** acts as a spatial anchor for memory, defining a strict two-dimensional geography for data flow.

```text
       [ Head / Peak ]   <--- Vertical Axis (Stack View)
              |               Elements are dropped from above:
              +> [Item]       - Chained push: `30 +> 20 +> list`
              |               - Head extraction hook: `^list`
              |
              |
              |
              +—————————————————— [ Tail / End ]   <--- Horizontal Axis (Queue View)
                                         <+ [Item]      Elements append to the right:
                                                        - Chained add: `list <+ 10 <+ 20`
                                                        - Tail extraction hook: `list^`
```

### 1. The Vertical Axis: Head (Top of the Stack)
The top-most vertex of the **L** represents the **Head** of the collection. It operates like a classic stack of documents where the most accessible item sits right at the peak.
* **`+>` (Push)**: Data falls vertically into the top. Right-associativity allows intuitive stacking syntax (`30 +> 20 +> list` means `20` goes first, then `30` lands on top of it).
* **`^list` (Prefix Pop)**: A vertical "hook" that lifts and pulls the top element off the peak.

### 2. The Horizontal Axis: Tail (End of the Queue)
The bottom-right vector of the **L** represents the **Tail** of the collection. It operates like a standard queue or service line where new data arrives at the rear end.
* **`<+` (Append)**: Data attaches horizontally to the right tail. Left-associativity allows continuous pipeline flow (`list <+ 10 <+ 20`).
* **`list^` (Postfix Pop Tail)**: A horizontal "hook" that snaps and detaches the very last element from the tail.

### Precedence Rule Note
In Swift, **postfix operators always take precedence over prefix operators**. 
If you combine both hooks on a single list without parentheses (e.g., `^list^`), the compiler will strictly evaluate the **postfix tail hook first**, stripping the last element before any prefix operation occurs.

---

## 1. List architecture

### Protocol Composition Blueprint
The `List` container implements thread safety and topology manipulation by combining lightweight, discrete structural components:

```text
              ┌──────────────────────────────────────┐
              │           List                       │
              └──────────────────────────────────────┘
                  │              │               │
  ┌───────────────▼────────┐ ┌───▼───────────┐ ┌─▼──────────────────────┐
  │ FrontModifiable        │ │ ElementRemover│ │ ListIterator           │
  │ (pushFront / popFront) │ │ (O(1) remove) │ │ (Read-locked forEach)  │
  └────────────────────────┘ └───────────────┘ └────────────────────────┘
                  │              │               │
                  └──────────────┼───────────────┘
                                 │
                     ┌───────────▼───────────┐
                     │       HasRWLock       │
                     │  (associatedtype Lock)│
                     └───────────────────────┘
```

* **`HasHead` / `HasTail` / `HasCount`**: Provide raw, unified layout hooks for referencing sequence borders (`Element?`) and tracking storage metrics (`Int`) under strict reference semantics.
* **`ObjectContainer`**: Provides access to the payload. `ListElement` stores its value directly, while `WeakListElement` holds its object weakly and exposes an optional value.

---

## 2. Core Functional Mechanisms

### Symmetrical O(1) Boundary Mutators
Mutations at either end of the container are processed in constant time (**O(1)**). The architecture leverages static extension routing bound by conditional trait requirements to synthesize default thread-isolated mutator code blocks:

```swift
// Extracted from FrontAppendable implementation blueprint
lock.writeLock()
if tail == nil { tail = element }
element.next = head
head?.prev = element
head = element
count += 1
lock.unlock()
```

### O(1) Intermediate Element Deletion (`ElementRemover`)
Arbitrary element excision completely bypasses linear traversal scans. When an explicit reference to a `ListElement` is captured, the `remove(_:)` routine isolates the segment, stitches adjacent neighbors together under an exclusive writer lock path, and decrements the internal tracking metric counter without touching other sequence elements.

```swift
public func remove(_ element: Element) {
    lock.writeLock()
    if let prev = element.prev { prev.next = element.next } else { head = element.next }
    if let next = element.next { next.prev = element.prev } else { tail = element.prev }
    element.next = nil
    element.prev = nil
    count -= 1
    lock.unlock()
}
```

### Traversal under a read lock

By default, the iterator acquires the read lock once, before reading the starting element. It keeps the lock while visiting elements and calling the handler, then releases it on completion, early return, or error. With a synchronizing lock, writers using the same lock wait for the whole traversal. `VoidLock` provides no synchronization.

Keep handlers short. Avoid mutating elements or calling APIs that lock the same list from inside a handler, because reentry can deadlock. For expensive work, collect the values you need during traversal and process them after the call returns.

`compactMap(_:)` collects transformed values and skips `nil` results. Pass `.backward` before the transform to traverse a doubly linked list from the tail. `compactMap()` collects all values as-is. Transforms run under the read lock. The returned array holds the same references for reference-type values.

`filtered(where:)` returns a new list of the same type with matching values in their original order. Its elements are independent of the source list. The predicate runs under the source list's read lock. On `WeakList`, the predicate receives only live objects and the returned list holds them weakly.

### Traversal with unlocked callbacks

Use `list.forEach(strategy: .unlockedHandling)` or `list.first(.backward, strategy: .unlockedHandling, where: predicate)` to run a value callback outside the read lock. If the list is mutated during traversal, which values are visited and their order are unspecified. Use `compactMap()` to collect a fixed set of values before starting expensive work. This strategy skips expired weak payloads and leaves cleanup to the default traversal.

`forwardIterator(strategy:handler:)` and `backwardIterator(strategy:handler:)` also accept the strategy when the direction is known at the call site.

### Cursor

`List` and `WeakList` have one cursor per list. Call `resetCursor()` to start at the head or `resetCursor(.backward)` to start at the tail. Read `cursorValue` to get its payload, and call `moveCursor()` or `moveCursor(.backward)` to move one element. Moving past an endpoint or removing the current element clears the cursor.

`++` moves the cursor forward and `--` moves it backward. Prefix forms such as `++list` return the element after the move. Postfix forms such as `list++` return the element before the move.

Use `insert(_:before:)` or `insert(_:after:)` to insert a value beside an existing element. `insertBeforeCursor(_:)` and `insertAfterCursor(_:)` use the current cursor and leave it in place. By default, insertion checks membership in O(n) and returns `nil` for an absent reference element. Pass `strategy: .assumingMembership` to update links in O(1) when the reference element is already linked to the list. Cursor-based insertion returns `nil` when the cursor is unset.

---

### Observing changes

Implement the `ListMutationObserver` hooks you need and register the observer with `attachObserver(_:)`. The list holds observers weakly. Registration subscribes to mutation notifications. Use a list traversal to read existing elements.

The list calls `listDidInsert` after insertion and `listDidRemove` after unlinking. These callbacks run synchronously outside the list's lock. Callbacks from concurrent operations may overlap. Synchronize any access to live element values or links.

### Sorting

`List` and `ForwardList` offer stable O(n log n) merge sort. Call `sort()` for ascending order on comparable values or supply a comparator with `sort(by:)`. Sorting reorders existing elements and runs the comparator under the write lock.

## 3. Idiomatic Usage Profiles

### Continuous Pipeline Feeding (Queue Layout)
Leverage left-associative data pipelines to feed data continuously into the collection's tail:

```swift
import os
import SwanList

let queue = List<String, OSAllocatedUnfairLock<Void>>()

// Horizontal pipelining via <+ operator
queue <+ "First Task" <+ "Second Task" <+ "Third Task"

// Dequeue from the head in FIFO order
while let task: String = ^queue {
    print("Processing: \(task)")
}
```

### Pushing Frames onto the Peak (Stack Layout)
Leverage right-associative vertical pipelines to stack entries on the collection's head:

```swift
import SwanCore
import SwanList

let stack = List<Int, VoidLock>()

// Vertical stacking via +> operator
100 +> 200 +> 300 +> stack

// Pop frames sequentially using prefix pop hooks
while let frame: Int = ^stack {
    print("Evaluating Frame: \(frame)")
}
```

### Dynamic Boundary Modifications
When operational boundaries are dictated at runtime, utilize dynamic target mapping via the `ModifyTarget` axis matrix:

```swift
import SwanCore
import SwanList

func insert<T: Sendable>(payload: T, into list: List<T, RWLock>, at target: ModifyTarget) {
    // Dynamically routes execution into pushFront or pushBack paths
    list.push(payload, target: target)
}
```

## Benchmarks

Median elapsed time in milliseconds on arm64 macOS in a Release build. Each median uses three measured runs after one warm-up. A dash indicates a combination that was not measured.

| Workload | `VoidLock` | `OSAllocatedUnfairLock` | `RWLock` |
| --- | ---: | ---: | ---: |
| Sequential append | 2.770 | 3.535 | 5.431 |
| Concurrent append | — | 10.724 | 143.202 |
| Concurrent traversal | 4.354 | 15.266 | 4.361 |
| Concurrent traversal with slow handlers | — | 294.692 | 73.201 |
| Mixed reads and writes | — | 4.151 | 2.130 |
| Element removal | — | 1.935 | 2.891 |

`RWLock` completed the concurrent scans in about 1/3.5 of the time taken by `OSAllocatedUnfairLock`, with no added delay. With a simulated 20 ms wait in each read handler, it completed in about a quarter of the time. `OSAllocatedUnfairLock` had the lower median for append workloads and element removal.

Run `python3 Benchmark/benchmark.py -n 5` from the package root to repeat the Release measurements and generate a Markdown report.
