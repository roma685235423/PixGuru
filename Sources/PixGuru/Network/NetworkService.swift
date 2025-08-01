import Foundation
import UIKit

// MARK: - NetworkService

/// Сервис, реализующий выполнение сетевых запросов с использованием `URLSession`.
///
/// `NetworkService` инкапсулирует логику построения URL, выполнения запросов, обработки ошибок и логирования.
/// Используется в качестве общего клиента для API.
///
/// Особенности:
/// - Кэширование через `URLCache.shared`
/// - Обработка ошибок с использованием перечисления `NetworkError`
/// - Поддержка отмены задач через `Task`
/// - Централизованное логирование запросов через `LoggerService`
final class NetworkService: @unchecked Sendable {

    // MARK: - Static Properties
    
    /// Синглтон-экземпляр `NetworkService` для общего использования.
    public static let shared = NetworkService()
    
    // MARK: - Private Properties
    
    /// Сессия URLSession с заданной конфигурацией.
    private let session: URLSession

    /// Декодер JSON-данных, используемый для преобразования ответов в модели.
    private let decoder: JSONDecoder

    // MARK: - Initializers
    
    /// Инициализирует `NetworkService` с заданной конфигурацией `URLSession`.
    ///
    /// - Parameter configuration: Конфигурация сессии. По умолчанию используется `.default`.
    private init(configuration: URLSessionConfiguration = .default) {
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        self.session = URLSession(configuration: configuration)
        self.decoder = JSONDecoder()
    }
}

// MARK: - ImageNetworkServiceProtocol

extension NetworkService: ImageNetworkServiceProtocol {
    
    /**
     Загружает изображение по указанному URL.

     - Parameter url: URL изображения.
     - Returns: Экземпляр `UIImage`, полученный по сети.
     - Throws: `NetworkError.invalidResponse`, если:
        - статус ответа не входит в диапазон 200...299,
        - или полученные данные не могут быть сконвертированы в изображение.
     */
    func loadImage(from url: URL) async throws -> UIImage {
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode),
              let image = UIImage(data: data) else {
            throw NetworkError.invalidResponse
        }

        return image
    }
}
