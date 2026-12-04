//
//  ImageLoader.swift
//  MovterNetwork
//
//  Created by Nurtore on 24.03.2026.
//

import UIKit

public final class ImageLoader {

    /// ~64 MB of decoded images; without a limit `NSCache` only evicts under memory pressure.
    private static let cacheCostLimit = 64 * 1024 * 1024

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = cacheCostLimit
        return cache
    }()

    private static let lock = NSLock()
    /// Callers waiting on a URL that is already being fetched, so one request serves all.
    private nonisolated(unsafe) static var inFlight: [String: [(UIImage?) -> Void]] = [:]

    /// `completion` is always called on the main thread, cache hit or not.
    public static func load(url: URL, completion: @escaping (UIImage?) -> Void) {
        let key = url.absoluteString

        if let cached = cache.object(forKey: key as NSString) {
            dispatchOnMain { completion(cached) }
            return
        }

        lock.lock()
        if inFlight[key] != nil {
            inFlight[key]?.append(completion)
            lock.unlock()
            return
        }
        inFlight[key] = [completion]
        lock.unlock()

        URLSession.shared.dataTask(with: url) { data, _, _ in
            let image = data.flatMap { UIImage(data: $0) }
            if let image, let data {
                cache.setObject(image, forKey: key as NSString, cost: data.count)
            }
            lock.lock()
            let waiting = inFlight.removeValue(forKey: key) ?? []
            lock.unlock()
            dispatchOnMain {
                for callback in waiting { callback(image) }
            }
        }.resume()
    }

    private static func dispatchOnMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }
}
