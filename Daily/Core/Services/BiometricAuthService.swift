import Foundation
import LocalAuthentication
import Observation

enum BiometricKind: String, Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    case none

    var systemImageName: String {
        switch self {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        case .none: return "lock.shield.fill"
        }
    }

    var localizationKey: String {
        switch self {
        case .faceID: return "security.biometric_face_id"
        case .touchID: return "security.biometric_touch_id"
        case .opticID: return "security.biometric_optic_id"
        case .none: return "security.biometric_generic"
        }
    }
}

/// Abstraction over `LAContext` so biometric authentication flows can be deterministically unit tested.
protocol BiometricAuthContextProviding: Sendable {
    func availableBiometricKind() -> BiometricKind
    func canEvaluateBiometrics() -> Bool
    func canEvaluateDeviceOwnerAuthentication() -> Bool
    func evaluate(policy: LAPolicy, localizedReason: String) async throws -> Bool
}

struct SystemBiometricAuthContextProvider: BiometricAuthContextProviding {
    func availableBiometricKind() -> BiometricKind {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID:
            return .faceID
        case .touchID:
            return .touchID
        case .opticID:
            return .opticID
        case .none:
            return .none
        @unknown default:
            return .none
        }
    }

    func canEvaluateBiometrics() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    func canEvaluateDeviceOwnerAuthentication() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    func evaluate(policy: LAPolicy, localizedReason: String) async throws -> Bool {
        // Always allocate a fresh LAContext per attempt so prior cached evaluations cannot bypass auth.
        let context = LAContext()
        context.localizedCancelTitle = nil
        return try await context.evaluatePolicy(policy, localizedReason: localizedReason)
    }
}

/// Manages Face ID / Touch ID protection across app launch, backgrounding, and Settings toggle verification.
@Observable
@MainActor
final class BiometricAuthService {
    private let contextProvider: BiometricAuthContextProviding

    private(set) var biometricKind: BiometricKind = .none
    private(set) var isBiometricsAvailable: Bool = false
    private(set) var isDeviceAuthenticationAvailable: Bool = false

    /// Fail-closed lock state: defaults to locked whenever biometric protection is enabled.
    private(set) var isLocked: Bool = false
    /// Privacy shield shown while app is transitioning through `.inactive` (app switcher snapshot).
    private(set) var isPrivacyShieldVisible: Bool = false
    private(set) var isAuthenticating: Bool = false
    private(set) var lastErrorKey: String?

    /// Prevents backgrounding/inactivity triggered by the iOS Face ID system prompt from causing an auth loop.
    private var suppressNextInactiveShield: Bool = false

    init(contextProvider: BiometricAuthContextProviding = SystemBiometricAuthContextProvider()) {
        self.contextProvider = contextProvider
        refreshHardwareAvailability()
    }

    func refreshHardwareAvailability() {
        biometricKind = contextProvider.availableBiometricKind()
        isBiometricsAvailable = contextProvider.canEvaluateBiometrics()
        isDeviceAuthenticationAvailable = contextProvider.canEvaluateDeviceOwnerAuthentication()
    }

    /// Configures initial fail-closed lock state during cold app launch once settings are loaded.
    func configureForLaunch(isProtectionEnabled: Bool) {
        refreshHardwareAvailability()
        isLocked = isProtectionEnabled
        isPrivacyShieldVisible = false
        lastErrorKey = nil
    }

    /// Updates privacy shield and lock state in response to SwiftUI `scenePhase` lifecycle transitions.
    func handleScenePhaseChange(
        isActive: Bool,
        isInactive: Bool,
        isBackground: Bool,
        isProtectionEnabled: Bool
    ) {
        guard isProtectionEnabled else {
            isLocked = false
            isPrivacyShieldVisible = false
            lastErrorKey = nil
            return
        }

        if isBackground {
            isLocked = true
            isPrivacyShieldVisible = false
            lastErrorKey = nil
        } else if isInactive {
            if !suppressNextInactiveShield && !isAuthenticating {
                isPrivacyShieldVisible = true
            }
        } else if isActive {
            isPrivacyShieldVisible = false
            refreshHardwareAvailability()
        }
    }

    /// Unlocks the app using Face ID / Touch ID (falling back to device passcode if biometrics are locked out or unavailable).
    @discardableResult
    func unlock(localizedReason: String) async -> Bool {
        guard !isAuthenticating else { return false }
        refreshHardwareAvailability()

        guard isDeviceAuthenticationAvailable || isBiometricsAvailable else {
            lastErrorKey = "security.error_unavailable"
            return false
        }

        isAuthenticating = true
        suppressNextInactiveShield = true
        lastErrorKey = nil
        defer {
            isAuthenticating = false
            suppressNextInactiveShield = false
        }

        // `.deviceOwnerAuthentication` uses Face ID / Touch ID first and offers iOS Passcode fallback
        // so users are never permanently locked out of their offline journal.
        do {
            let authenticated = try await contextProvider.evaluate(
                policy: .deviceOwnerAuthentication,
                localizedReason: localizedReason
            )
            if authenticated {
                isLocked = false
                isPrivacyShieldVisible = false
                lastErrorKey = nil
                HapticFeedback.impact(.light, intensity: 0.7)
                return true
            } else {
                isLocked = true
                lastErrorKey = "security.error_failed"
                HapticFeedback.error()
                return false
            }
        } catch let error as LAError {
            isLocked = true
            lastErrorKey = mapErrorKey(error)
            if error.code != .userCancel && error.code != .systemCancel && error.code != .appCancel {
                HapticFeedback.error()
            }
            return false
        } catch {
            isLocked = true
            lastErrorKey = "security.error_failed"
            HapticFeedback.error()
            return false
        }
    }

    /// Requires a live biometric / owner verification before enabling or disabling biometric lock in Settings.
    func verifyBeforeChangingSetting(
        enabling: Bool,
        localizedReason: String
    ) async -> Bool {
        guard !isAuthenticating else { return false }
        refreshHardwareAvailability()

        if enabling && !isBiometricsAvailable && !isDeviceAuthenticationAvailable {
            lastErrorKey = "security.error_unavailable"
            return false
        }

        isAuthenticating = true
        suppressNextInactiveShield = true
        lastErrorKey = nil
        defer {
            isAuthenticating = false
            suppressNextInactiveShield = false
        }

        let policy: LAPolicy = enabling && isBiometricsAvailable
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        do {
            let verified = try await contextProvider.evaluate(
                policy: policy,
                localizedReason: localizedReason
            )
            if verified {
                isLocked = false
                lastErrorKey = nil
                HapticFeedback.impact(.medium, intensity: 0.85)
                return true
            } else {
                lastErrorKey = "security.error_failed"
                HapticFeedback.error()
                return false
            }
        } catch let error as LAError {
            lastErrorKey = mapErrorKey(error)
            if error.code != .userCancel && error.code != .systemCancel && error.code != .appCancel {
                HapticFeedback.error()
            }
            return false
        } catch {
            lastErrorKey = "security.error_failed"
            HapticFeedback.error()
            return false
        }
    }

    func clearError() {
        lastErrorKey = nil
    }

    private func mapErrorKey(_ error: LAError) -> String {
        switch error.code {
        case .userCancel, .systemCancel, .appCancel:
            return "security.error_cancelled"
        case .biometryNotEnrolled:
            return "security.error_not_enrolled"
        case .biometryNotAvailable, .passcodeNotSet:
            return "security.error_unavailable"
        case .biometryLockout:
            return "security.error_lockout"
        default:
            return "security.error_failed"
        }
    }
}
