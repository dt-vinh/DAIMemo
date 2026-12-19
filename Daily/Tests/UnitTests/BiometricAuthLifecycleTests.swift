import LocalAuthentication
import SwiftData
import XCTest
@testable import Daily

private final class MockBiometricAuthContextProvider: BiometricAuthContextProviding, @unchecked Sendable {
    var kind: BiometricKind = .faceID
    var biometricsAvailable: Bool = true
    var deviceAuthAvailable: Bool = true
    var shouldSucceed: Bool = true
    var errorToThrow: Error?
    private(set) var evaluateCallCount: Int = 0
    private(set) var lastEvaluatedPolicy: LAPolicy?

    func availableBiometricKind() -> BiometricKind { kind }
    func canEvaluateBiometrics() -> Bool { biometricsAvailable }
    func canEvaluateDeviceOwnerAuthentication() -> Bool { deviceAuthAvailable }

    func evaluate(policy: LAPolicy, localizedReason: String) async throws -> Bool {
        evaluateCallCount += 1
        lastEvaluatedPolicy = policy
        if let errorToThrow {
            throw errorToThrow
        }
        return shouldSucceed
    }
}

@MainActor
final class BiometricAuthLifecycleTests: XCTestCase {
    func testColdLaunchFailsClosedWhenProtectionEnabled() {
        let mock = MockBiometricAuthContextProvider()
        let service = BiometricAuthService(contextProvider: mock)

        service.configureForLaunch(isProtectionEnabled: true)
        XCTAssertTrue(service.isLocked, "Cold launch must start locked when biometric lock is enabled")
        XCTAssertEqual(service.biometricKind, .faceID)

        service.configureForLaunch(isProtectionEnabled: false)
        XCTAssertFalse(service.isLocked, "Cold launch must stay unlocked when biometric lock is disabled")
    }

    func testBackgroundRelocksAndInactiveShowsPrivacyShield() async {
        let mock = MockBiometricAuthContextProvider()
        let service = BiometricAuthService(contextProvider: mock)
        service.configureForLaunch(isProtectionEnabled: true)

        let unlocked = await service.unlock(localizedReason: "Unlock")
        XCTAssertTrue(unlocked)
        XCTAssertFalse(service.isLocked)
        XCTAssertEqual(mock.lastEvaluatedPolicy, .deviceOwnerAuthentication)

        // App switcher snapshot (.inactive) covers content without immediately losing unlocked state
        service.handleScenePhaseChange(
            isActive: false,
            isInactive: true,
            isBackground: false,
            isProtectionEnabled: true
        )
        XCTAssertTrue(service.isPrivacyShieldVisible)

        // Full backgrounding re-locks fail-closed
        service.handleScenePhaseChange(
            isActive: false,
            isInactive: false,
            isBackground: true,
            isProtectionEnabled: true
        )
        XCTAssertTrue(service.isLocked)
        XCTAssertFalse(service.isPrivacyShieldVisible)
    }

    func testFailedOrCancelledUnlockRemainsLockedWithErrorKey() async {
        let mock = MockBiometricAuthContextProvider()
        mock.errorToThrow = LAError(.userCancel)
        let service = BiometricAuthService(contextProvider: mock)
        service.configureForLaunch(isProtectionEnabled: true)

        let unlocked = await service.unlock(localizedReason: "Unlock")
        XCTAssertFalse(unlocked)
        XCTAssertTrue(service.isLocked)
        XCTAssertEqual(service.lastErrorKey, "security.error_cancelled")
    }

    func testTogglingSettingInAppContainerRequiresVerificationAndPersists() async throws {
        let mock = MockBiometricAuthContextProvider()
        let authService = BiometricAuthService(contextProvider: mock)
        let container = AppContainer(
            clock: MockClock(year: 2026, month: 12, day: 19, hour: 9, minute: 0),
            inMemory: true,
            biometricAuth: authService
        )

        // Failed auth must NOT enable protection
        mock.shouldSucceed = false
        let deniedEnable = try await container.setBiometricLockEnabled(true)
        XCTAssertFalse(deniedEnable)
        XCTAssertEqual(container.settings?.biometricLockEnabled, false)

        // Successful auth enables protection and persists in SwiftData
        mock.shouldSucceed = true
        let enabled = try await container.setBiometricLockEnabled(true)
        XCTAssertTrue(enabled)
        XCTAssertEqual(container.settings?.biometricLockEnabled, true)

        // Disabling also requires verification; cancel keeps lock enabled
        mock.errorToThrow = LAError(.userCancel)
        let cancelledDisable = try await container.setBiometricLockEnabled(false)
        XCTAssertFalse(cancelledDisable)
        XCTAssertEqual(container.settings?.biometricLockEnabled, true)

        // Verified disable turns protection off
        mock.errorToThrow = nil
        mock.shouldSucceed = true
        let disabled = try await container.setBiometricLockEnabled(false)
        XCTAssertTrue(disabled)
        XCTAssertEqual(container.settings?.biometricLockEnabled, false)
    }
}
