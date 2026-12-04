//
//  ErrorHandlingInterceptor.swift
//  Movter
//
//  Created by Nurtore on 29.09.2026.
//

import Alamofire
import Foundation
import MovterCore

public final class ErrorHandlingInterceptor: RequestInterceptor {
    private let logger: LoggerProtocol

    public init(logger: LoggerProtocol) {
        self.logger = logger
    }

    public func adapt(_ urlRequest: URLRequest, for session: Session, completion: @escaping (Result<URLRequest, Error>) -> Void) {
        var adaptedRequest = urlRequest

        let requestId = UUID().uuidString
        adaptedRequest.setValue(requestId, forHTTPHeaderField: "X-Request-ID")

        if let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            adaptedRequest.setValue(appVersion, forHTTPHeaderField: "X-App-Version")
        }

        completion(.success(adaptedRequest))
    }

    public func retry(_ request: Request, for session: Session, dueTo error: Error, completion: @escaping (RetryResult) -> Void) {
        guard let response = request.task?.response as? HTTPURLResponse else {
            // No response at all: a URLSession timeout or a dropped connection. These are
            // exactly the failures worth retrying, so they must not fall through here.
            if Self.isRetryableTransportError(error) {
                handleTimeoutError(request: request, completion: completion)
            } else {
                completion(.doNotRetryWithError(error))
            }
            return
        }

        let statusCode = response.statusCode
        let requestId = request.request?.value(forHTTPHeaderField: "X-Request-ID") ?? "unknown"

        logger.debug("Handling error for request \(requestId), status: \(statusCode)")

        switch statusCode {
        case 429:
            handleRateLimitError(request: request, completion: completion)

        case 500...599:
            handleServerError(request: request, statusCode: statusCode, completion: completion)

        case 408:
            handleTimeoutError(request: request, completion: completion)

        default:
            completion(.doNotRetryWithError(error))
        }
    }

    private func handleRateLimitError(request: Request, completion: @escaping (RetryResult) -> Void) {
        if let response = request.task?.response as? HTTPURLResponse,
           let retryAfterString = response.value(forHTTPHeaderField: "Retry-After"),
           let retryAfter = TimeInterval(retryAfterString) {
            logger.debug("Rate limited, retrying after \(retryAfter) seconds")
            completion(.retryWithDelay(retryAfter))
        } else {
            logger.debug("Rate limited, retrying after 5 seconds")
            completion(.retryWithDelay(5.0))
        }
    }

    private func handleServerError(request: Request, statusCode: Int, completion: @escaping (RetryResult) -> Void) {
        let retryCount = request.retryCount
        let maxRetries = 3

        if retryCount < maxRetries {
            let delay = min(pow(2.0, Double(retryCount)), 10.0)
            logger.debug("Server error \(statusCode), retry \(retryCount + 1)/\(maxRetries) after \(delay)s")
            completion(.retryWithDelay(delay))
        } else {
            logger.debug("Server error \(statusCode), max retries reached")
            completion(.doNotRetryWithError(NetworkError.serverError(statusCode)))
        }
    }

    /// Network-level failures that are worth another attempt.
    private static func isRetryableTransportError(_ error: Error) -> Bool {
        let underlying = (error.asAFError?.underlyingError ?? error) as NSError
        guard underlying.domain == NSURLErrorDomain else { return false }
        switch underlying.code {
        case NSURLErrorTimedOut,
             NSURLErrorNetworkConnectionLost,
             NSURLErrorCannotConnectToHost,
             NSURLErrorDNSLookupFailed,
             NSURLErrorCannotFindHost:
            return true
        default:
            return false
        }
    }

    private func handleTimeoutError(request: Request, completion: @escaping (RetryResult) -> Void) {
        let retryCount = request.retryCount
        let maxRetries = 2

        if retryCount < maxRetries {
            let delay = Double(retryCount + 1) * 2.0 
            logger.debug("Request timeout, retry \(retryCount + 1)/\(maxRetries) after \(delay)s")
            completion(.retryWithDelay(delay))
        } else {
            logger.debug("Request timeout, max retries reached")
            completion(.doNotRetryWithError(NetworkError.timeoutError))
        }
    }
}

