import Darwin
import Foundation
import os

/// A function in a private or undocumented framework, resolved at runtime.
///
/// Latte depends on a handful of these (IOAVService I2C, SkyLight rotation,
/// DisplayServices brightness). Resolving them here, once per process, keeps
/// the unsafe cast in one place and gives every missing symbol the same
/// visible failure instead of a link error or a silent no-op.
public struct PrivateSymbol<Function>: Sendable {
    public let frameworkPath: String
    public let name: String

    public init(frameworkPath: String, name: String) {
        self.frameworkPath = frameworkPath
        self.name = name
    }

    /// The function, loaded on first use. System frameworks live for the
    /// process lifetime, so handles are never closed.
    public func resolve() throws -> Function {
        // Addresses are cached as integers because raw pointers are not Sendable.
        let address = try PrivateSymbolCache.shared.withLock { cache -> UInt in
            let key = "\(frameworkPath)#\(name)"
            if let cached = cache[key] {
                return cached
            }
            guard let handle = dlopen(frameworkPath, RTLD_LAZY | RTLD_NOLOAD) ?? dlopen(frameworkPath, RTLD_LAZY) else {
                throw DisplayControlError.privateAPIUnavailable(frameworkPath)
            }
            guard let symbol = dlsym(handle, name) else {
                throw DisplayControlError.privateAPIUnavailable(name)
            }
            let address = UInt(bitPattern: symbol)
            cache[key] = address
            return address
        }
        guard let pointer = UnsafeMutableRawPointer(bitPattern: address) else {
            throw DisplayControlError.privateAPIUnavailable(name)
        }
        return unsafeBitCast(pointer, to: Function.self)
    }
}

private enum PrivateSymbolCache {
    static let shared = OSAllocatedUnfairLock<[String: UInt]>(initialState: [:])
}

/// The framework paths Latte resolves symbols from.
public enum PrivateFrameworks {
    public static let ioKit = "/System/Library/Frameworks/IOKit.framework/IOKit"
    public static let skyLight = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    public static let displayServices = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
}
