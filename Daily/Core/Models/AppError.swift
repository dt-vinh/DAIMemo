import Foundation

/// Typed domain errors mapped directly to PRD §14.1 Message Catalog (no raw technical errors on UI).
enum DailyError: Error, Equatable, Sendable {
    case storeInitializationFailed
    case persistenceFailed
    case dateChanged(expected: String, current: String)
    case futureDateNotAllowed
    case pastCheckInNotAllowed
    case clockBeforeTrackingStart
    case titleExceedsLimit(count: Int, max: Int)
    case contentExceedsLimit(count: Int, max: Int)
    case invalidDateRange
    case photoLimitExceeded(max: Int)
    case photoProcessingFailed

    var messageKey: String {
        switch self {
        case .storeInitializationFailed:
            return "msg.store_init_error"
        case .persistenceFailed:
            return "msg.save_error"
        case .dateChanged:
            return "msg.date_changed"
        case .futureDateNotAllowed:
            return "msg.future_date"
        case .pastCheckInNotAllowed:
            return "msg.past_checkin_disabled"
        case .clockBeforeTrackingStart:
            return "msg.clock_before_start"
        case .titleExceedsLimit:
            return "msg.title_limit_exceeded"
        case .contentExceedsLimit:
            return "msg.content_limit_exceeded"
        case .invalidDateRange:
            return "search.invalid_range"
        case .photoLimitExceeded:
            return "msg.photo_limit_exceeded"
        case .photoProcessingFailed:
            return "msg.photo_processing_failed"
        }
    }
}
