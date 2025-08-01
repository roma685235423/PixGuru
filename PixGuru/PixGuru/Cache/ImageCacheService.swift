import UIKit

// MARK: - ImageCacheService

/// Сервис для асинхронной загрузки и кэширования изображений в оперативной памяти.
///
/// `ImageCacheService` реализует простой in-memory кэш на основе словаря `[URL: UIImage]`
/// с поддержкой ограничений по количеству и общему размеру. Кэш потокобезопасен и использует
/// `NSLock` для синхронизации доступа. Также предусмотрена интеграция с `LoggerService`
/// и `ImageNetworkServiceProtocol` для логирования и сетевой загрузки.
///
/// Используется для снижения сетевой нагрузки и ускорения отображения изображений.
///
/// - Ограничения:
///   - Максимум 50 изображений в кэше.
///   - Общий объём кэша — до 150MB.
public final class ImageCacheService: @unchecked Sendable {
    
    // MARK: - Shared Instance
    
    /// Синглтон экземпляр `ImageCacheService`.
    public static let shared = ImageCacheService()
    
    // MARK: - Public Properties
    
    /// Максимальное количество изображений.
    public var countLimit = 100
    /// Максимальный общий размер кэша в байтах (200 MB).
    public var totalCostLimit = 200 * 1024 * 1024
    
    // MARK: - Private Properties
    
    /// Хранилище кэшированных изображений.
    private var cache: [URL: UIImage] = [:]
    /// Порядок вставки URL в кэш — используется для удаления устаревших элементов (FIFO).
    private var cacheOrder: [URL] = []
    /// Лок для синхронизации доступа к кэшу.
    private let lock = NSLock()
    /// Сетевой сервис для загрузки изображений.
    private let networkService: ImageNetworkServiceProtocol
    /// Текущее количество изображений в кэше.
    private var imageCount: Int = 0
    /// Общий объём кэшированных данных в байтах.
    private var totalCacheSize: Int = 0

       // MARK: - Initializers

       /// Приватный инициализатор с возможностью внедрения сетевого сервиса.
       ///
       /// - Parameter networkService: Сервис загрузки изображений. По умолчанию — `NetworkService.shared`.
       private init(networkService: ImageNetworkServiceProtocol = NetworkService.shared) {
           self.networkService = networkService
       }
    
    // MARK: - Public Methods
    
    /// Загружает изображение по указанному URL.
    ///
    /// Выполняет поиск в кэше, если изображение отсутствует — загружает через `ImageNetworkServiceProtocol`,
    /// добавляет в кэш и возвращает результат. Поддерживает отмену через `TaskCancellationHandler`.
    ///
    /// - Parameter url: URL изображения.
    /// - Returns: `UIImage`, полученное из кэша или сети.
    /// - Throws: `NetworkError`, если загрузка или декодирование не удалось.
    public func loadImage(from url: URL) async throws -> (image: UIImage, isFromCache: Bool) {
        if let cachedImage = await getCachedImage(for: url) {
            return (cachedImage, true)
        }

        let task = Task {
            let image = try await networkService.loadImage(from: url)
            setCachedImage(image, for: url)
            return image
        }

        let image = try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }

        return (image, false)
    }
}

// MARK: - Private Methods

private extension ImageCacheService {
    
    /// Возвращает изображение из кэша, если оно присутствует.
    ///
    /// - Parameter key: URL изображения.
    /// - Returns: `UIImage?` — закэшированное изображение или `nil`.
    func getCachedImage(for key: URL) async -> UIImage? {
        await withCheckedContinuation { continuation in
            lock.lock()
            let image = cache[key]
            lock.unlock()
            continuation.resume(returning: image)
        }
    }
    
    /// Сохраняет изображение в кэш с учётом лимитов по объему и количеству.
    ///
    /// При необходимости удаляет устаревшие элементы, чтобы освободить место.
    ///
    /// - Parameters:
    ///   - image: Изображение, которое нужно сохранить.
    ///   - key: URL изображения.
    func setCachedImage(_ image: UIImage, for key: URL) {
        lock.lock()
        defer { lock.unlock() }
        
        let imageSize = imageDataSize(image)
        
        while (imageCount >= countLimit || totalCacheSize + imageSize > totalCostLimit) && !cache.isEmpty {
            if let oldestURL = cacheOrder.first {
                if let oldestImage = cache[oldestURL] {
                    imageCount -= 1
                    totalCacheSize -= imageDataSize(oldestImage)
                    cache.removeValue(forKey: oldestURL)
                    cacheOrder.removeFirst()
                    var message = "Evicted image from cache: \(oldestURL.absoluteString). Count: \(imageCount)"
                    message += ", Total size: \(totalCacheSize) bytes"
                }
            }
        }
        
        cache[key] = image
        cacheOrder.append(key)
        imageCount += 1
        totalCacheSize += imageSize
    }
    
    
    /// Оценивает примерный размер изображения в байтах.
    ///
    /// - Parameter image: Изображение для оценки.
    /// - Returns: Размер в байтах.
    func imageDataSize(_ image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 1 }
        return cgImage.bytesPerRow * cgImage.height
    }
}
