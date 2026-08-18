//
//  BenchmarkTimer.swift
//  kokoro-ios
//
//  Created by Valerii Ivanov on 18.08.2026.
//  Copyright © 2026 TapMediaLtd. All rights reserved.
//

import Foundation

public final class BenchmarkTimer {
  private final class Timing {
    let id: String
    let parent: Timing?

    private var start = DispatchTime.now()
    private var finish: DispatchTime?
    private var childTasks: [Timing] = []
    private var delta: UInt64 = 0
    private let lock = NSLock()

    init(id: String, parent: Timing?) {
      self.id = id
      self.parent = parent
      parent?.append(self)
    }

    private func append(_ child: Timing) {
      lock.lock()
      childTasks.append(child)
      lock.unlock()
    }

    func startTimer() {
      lock.lock()
      start = DispatchTime.now()
      lock.unlock()
    }

    func stop() {
      lock.lock()
      finish = DispatchTime.now()
      delta += finish!.uptimeNanoseconds - start.uptimeNanoseconds
      lock.unlock()
    }

    func log(spaces: Int = 0) {
      lock.lock()
      guard finish != nil else {
        lock.unlock()
        return
      }
      let seconds = String(format: "%.4f", Double(delta) / 1_000_000_000)
      let message = String(repeating: " ", count: spaces) + id + ": " + seconds + " sec"
      let children = childTasks
      lock.unlock()
      Swift.print(message)
      children.forEach { $0.log(spaces: spaces + 2) }
    }

    var deltaTime: Double {
      lock.lock()
      let time = Double(delta) / 1_000_000_000
      lock.unlock()
      return time
    }

  }

  nonisolated(unsafe) public static let shared = BenchmarkTimer()

  private var timers: [String: Timing] = [:]
  private let timersLock = NSLock()

  private init() {}

  @discardableResult
  private func create(id: String, parent parentId: String? = nil) -> Timing? {
    timersLock.lock()
    defer { timersLock.unlock() }
    guard timers[id] == nil else { return timers[id] }
    var parent: Timing?
    if let parentId {
      parent = timers[parentId]
      guard parent != nil else { return nil }
    }
    let timing = Timing(id: id, parent: parent)
    timers[id] = timing
    return timing
  }

  private func stop(id: String) {
    timersLock.lock()
    let timing = timers[id]
    timersLock.unlock()
    timing?.stop()
  }

  private func printLogs(id: String) {
    timersLock.lock()
    let timing = timers[id]
    timersLock.unlock()
    timing?.log()
  }

  private func reset() {
    timersLock.lock()
    timers = [:]
    timersLock.unlock()
  }

  private func getTime(id: String) -> Double? {
    timersLock.lock()
    let timing = timers[id]
    timersLock.unlock()
    return timing?.deltaTime
  }

  #if DEBUG
  static public func print() {
    shared.timersLock.lock()
    let timers = shared.timers
    shared.timersLock.unlock()
    for (id, timing) in timers where timing.parent == nil {
      shared.printLogs(id: id)
    }
  }

  static public func reset() {
    shared.reset()
  }

  @inline(__always) public static func startTimer(_ id: String, _ parent: String? = nil) {
    shared.create(id: id, parent: parent)?.startTimer()
  }

  @inline(__always) public static func stopTimer(_ id: String) {
    shared.stop(id: id)
  }

  @inline(__always) public static func getTimeInSec(_ id: String) -> Double? {
    shared.getTime(id: id)
  }
  #else
  static public func print() {}
  static public func reset() {}
  @inline(__always) public static func startTimer(_ id: String, _ parent: String? = nil) {}
  @inline(__always) public static func stopTimer(_ id: String) {}
  @inline(__always) public static func getTimeInSec(_ id: String) -> Double? { 0.0 }
  #endif
}
