import Foundation
import UIKit

// MARK: - ImageNetworkServiceProtocol

/// Протокол для загрузки изображений через сеть.
protocol ImageNetworkServiceProtocol {
    /// Загружает изображение по URL с использованием кэша.
    ///
    /// - Parameter url: URL изображения.
    /// - Returns: Загруженное изображение `UIImage`.
    /// - Throws: `NetworkError` при ошибке загрузки.
    func loadImage(from url: URL) async throws -> UIImage
}
