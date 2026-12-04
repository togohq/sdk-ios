import Foundation

/// Who the app last said is signed in, readable off the engine's queue — so
/// `identify()` can answer at once whether it sends anything, instead of
/// waiting for the queue's disk writes on the app's main thread.
public final class SignedInUser: @unchecked Sendable {
  private let lock = NSLock()
  private var userId: String?

  /// False when this is the user already signed in, for whom nothing is sent.
  public func identify(_ id: String) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    if userId == id { return false }
    userId = id
    return true
  }

  public func clear() {
    lock.lock()
    userId = nil
    lock.unlock()
  }

  /// The user a relaunch finds stored, unless the app has already named one.
  func restore(_ stored: String?) {
    lock.lock()
    if userId == nil { userId = stored }
    lock.unlock()
  }
}
