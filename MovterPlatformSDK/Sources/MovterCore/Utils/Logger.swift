//
//  Logger.swift
//  Movter
//
//  Created by Nurtore on 28.09.2026.
//

import Foundation
import os.log

public enum LogLevel: Equatable, Sendable {
    case debug
    case info
    case warning
    case error
}

/// A conformer implements `log(_:level:file:function:line:)` only. The level-specific
/// calls (`debug`, `info`, …) are extension methods carrying the `#file`/`#line` defaults.
///
/// They deliberately do not mirror the requirement's signature: an extension method with
/// the same signature as the requirement it "defaults" becomes that requirement's witness
/// and calls itself, so the first conformer to leave a method out would overflow the stack
/// on its first log line.
public protocol LoggerProtocol {
    func log(_ message: String, level: LogLevel, file: String, function: String, line: Int)
}

public extension LoggerProtocol {
    func debug(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .debug, file: file, function: function, line: line)
    }

    func info(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .info, file: file, function: function, line: line)
    }

    func warning(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .warning, file: file, function: function, line: line)
    }

    func error(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .error, file: file, function: function, line: line)
    }
}

public final class Logger: LoggerProtocol {
    private let osLog = OSLog(subsystem: "com.movter.app", category: "default")

    public init() {}

    public func log(
        _ message: String,
        level: LogLevel,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
#if DEBUG
        let fileName = (file as NSString).lastPathComponent
        let logMessage = "[\(fileName):\(line)] \(function) - \(message)"
        os_log("%{public}@", log: osLog, type: Self.osLogType(for: level), logMessage)
#endif
    }

    private static func osLogType(for level: LogLevel) -> OSLogType {
        switch level {
        case .debug: return .debug
        case .info: return .info
        case .warning: return .default
        case .error: return .error
        }
    }
}
