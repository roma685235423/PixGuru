import UIKit
import ObjectiveC

public enum ImageLoadError: Error {
    case urlMismatch
}

/// Ключ, используемый для ассоциирования задачи загрузки изображения (`Task<Void, Never>`) с экземпляром `UIImageView`.
///
/// Используется в `objc_getAssociatedObject` / `objc_setAssociatedObject` для хранения и отмены текущей загрузки.
@MainActor private let imageLoadTaskKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

/// Ключ, используемый для ассоциирования текущего `URL` изображения с экземпляром `UIImageView`.
///
/// Позволяет проверить, что загруженное изображение соответствует актуальному запросу.
@MainActor private let currentImageURLKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

/// Ключ, используемый для ассоциирования `UIActivityIndicatorView` с экземпляром `UIImageView`.
///
/// Используется для отображения индикатора загрузки поверх картинки.
@MainActor private let loaderKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

/**
 Расширение `UIImageView`, добавляющее удобную асинхронную загрузку изображений с:
 - Поддержкой отмены предыдущей загрузки при переиспользовании (например, в ячейках).
 - Кэшированием через `ImageCacheService`.
 - Анимацией появления изображения.
 - Индикацией загрузки через встроенный `UIActivityIndicatorView`.

 > Используется в ячейках коллекций/таблиц или в любом UI, где требуется динамическая подгрузка изображений.
 */
extension UIImageView {
    
    /// Ассоциированная задача загрузки, позволяющая управлять отменой и состоянием.
    private var imageLoadTask: Task<Void, Never>? {
        get { objc_getAssociatedObject(self, imageLoadTaskKey) as? Task<Void, Never> }
        set { objc_setAssociatedObject(self, imageLoadTaskKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
    
    /// URL текущего изображения — используется для избежания установки устаревших данных при асинхронной загрузке.
    private var currentImageURL: URL? {
        get { objc_getAssociatedObject(self, currentImageURLKey) as? URL }
        set { objc_setAssociatedObject(self, currentImageURLKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
    
    /**
     Загружает изображение по указанному URL с возможностью анимации, placeholder'ом и отображением лоадера.

     - Parameters:
        - url: URL изображения для загрузки.
        - placeholder: Изображение-заглушка, отображаемое при ошибке или отмене загрузки (по умолчанию `nil`).
        - animated: Добавлять ли анимацию появления изображения (по умолчанию `true`).
        - showLoader: Показывать ли индикатор загрузки поверх `UIImageView` (по умолчанию `true`).
     */
    public func setImage(
        from url: URL,
        placeholder: UIImage? = nil,
        animated: Bool = true,
        showLoader: Bool = true,
        contentMode: UIView.ContentMode = .scaleAspectFit,
        completion: ((Result<CGSize, Error>) -> Void)? = nil
    ) {
        imageLoadTask?.cancel()
        currentImageURL = url
        image = nil
        if showLoader { loader.startAnimating() }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }

            defer { loader.stopAnimating() }

            do {
                let (image, isFromCache) = try await ImageCacheService.shared.loadImage(from: url)
                guard url == self.currentImageURL else {
                    completion?(.failure(ImageLoadError.urlMismatch))
                    return
                }

                let applyImage = {
                    self.image = image
                    self.contentMode = contentMode
                }

                if animated && !isFromCache {
                    UIView.transition(
                        with: self,
                        duration: 0.3,
                        options: .transitionCrossDissolve,
                        animations: applyImage
                    )
                } else {
                    applyImage()
                }
                completion?(.success(image.size))
            } catch {
                self.image = placeholder
                completion?(.failure(error))
            }
        }

        imageLoadTask = task
    }
    
    /// Сбрасывает текущую задачу загрузки изображения (например, в `prepareForReuse`)
    public func cancelImageLoad() {
        imageLoadTask?.cancel()
        imageLoadTask = nil
        currentImageURL = nil
        loader.stopAnimating()
    }
}

extension UIImageView {
   
    /// Ассоциированный `UIActivityIndicatorView`, отображаемый по центру изображения во время загрузки.
    ///
    /// Создаётся один раз и переиспользуется, добавляется к `UIImageView` как subview.
    private var loader: UIActivityIndicatorView {
            if let existing = objc_getAssociatedObject(self, loaderKey) as? UIActivityIndicatorView {
                return existing
            }
            let newLoader = UIActivityIndicatorView(style: .large)
            newLoader.hidesWhenStopped = true
            newLoader.color = .black
            newLoader.translatesAutoresizingMaskIntoConstraints = false
            addSubview(newLoader)
            NSLayoutConstraint.activate([
                newLoader.centerXAnchor.constraint(equalTo: centerXAnchor),
                newLoader.centerYAnchor.constraint(equalTo: centerYAnchor)
            ])
            objc_setAssociatedObject(self, loaderKey, newLoader, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            return newLoader
        }
}
