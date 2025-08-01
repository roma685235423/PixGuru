import Foundation

// MARK: - Network Errors

/// Перечисление, представляющее возможные ошибки при выполнении сетевых запросов.
///
/// `NetworkError` используется для обработки и интерпретации ошибок,
/// возникающих на различных этапах выполнения сетевого запроса: от формирования URL до обработки ответа.
///
/// Соответствует протоколу `LocalizedError` для предоставления человекочитаемых описаний ошибок.
enum NetworkError: Error, LocalizedError {

    /// Ошибка, возникающая при формировании недействительного или некорректного URL.
    case invalidURL

    /// Ошибка, переданная из сетевого слоя (`URLSession` или другой низкоуровневой реализации).
    /// Содержит вложенную ошибку типа `Error`.
    case networkError(Error)

    /// Ошибка, связанная с получением некорректного или непредусмотренного ответа от сервера.
    case invalidResponse

    /// Ошибка декодирования полученных данных.
    /// Содержит вложенную ошибку, описывающую причину сбоя при декодировании (`DecodingError` и т. п.).
    case decodingError(Error? = nil)

    /// Ошибка, возвращённая сервером, содержащая текстовое сообщение об ошибке.
    case serverError(String)

    /// Ошибка, возникающая при отсутствии данных в ответе.
    case dataLoss

    /// Текстовое описание ошибки для отображения пользователю или логирования.
    ///
    /// Возвращает локализованное описание, соответствующее конкретному случаю ошибки.
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Недействительный URL"
        case .networkError(let error):
            return "Ошибка сети: \(error.localizedDescription)"
        case .invalidResponse:
            return "Недействительный ответ сервера"
        case .decodingError(let error):
            guard let error = error else {
                return "Ошибка декодирования ответа"
            }
            return "Ошибка декодирования: \(error.localizedDescription)"
        case .serverError(let message):
            return "Ошибка сервера: \(message)"
        case .dataLoss:
            return "Данные не получены"
        }
    }
}
