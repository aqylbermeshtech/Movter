//
//  NetworkService.swift
//  Movter
//
//  Created by Nurtore on 28.09.2026.
//

import Alamofire
import Foundation
import MovterCore


public protocol NetworkServiceProtocol {
    /// Performs a request through the Alamofire session: request IDs, retry with backoff
    /// on 429/5xx/timeouts, and HTTP logging.
    func request(_ request: URLRequest) async throws -> (Data, URLResponse)
}

public final class NetworkService: NetworkServiceProtocol {
    public static let shared = NetworkService()

    private let session: Session
    private let logger: LoggerProtocol

    public init(logger: LoggerProtocol = Logger()) {
        self.logger = logger

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30.0
        configuration.timeoutIntervalForResource = 60.0
        configuration.urlCache = URLCache.shared
        configuration.requestCachePolicy = .useProtocolCachePolicy

        let loggingInterceptor = LoggingInterceptor(logger: logger)
        let errorInterceptor = ErrorHandlingInterceptor(logger: logger)

        self.session = Session(
            configuration: configuration,
            interceptor: Interceptor(
                adapters: [errorInterceptor],
                retriers: [errorInterceptor]
            ),
            eventMonitors: [loggingInterceptor]
        )
    }

    // MARK: - Request (Alamofire)

    public func request(_ request: URLRequest) async throws -> (Data, URLResponse) {
        return try await withCheckedThrowingContinuation { continuation in
            session.request(request)
                .validate()
                .responseData { response in
                    switch response.result {
                    case .success(let data):
                        if let httpResponse = response.response {
                            continuation.resume(returning: (data, httpResponse))
                        } else {
                            continuation.resume(throwing: NetworkError.invalidResponse)
                        }
                    case .failure(let error):
                        if let statusCode = response.response?.statusCode,
                           statusCode != 401,
                           let apiError = NetworkError.fromResponseBody(response.data, statusCode: statusCode) {
                            continuation.resume(throwing: apiError)
                        } else {
                            continuation.resume(throwing: NetworkError.from(error))
                        }
                    }
                }
        }
    }
}

