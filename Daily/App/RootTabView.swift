import SwiftUI

enum DailyTab: Hashable {
    case today
    case calendar
    case statistics
    case settings
}

/// V1.1 4-tab shell matching PRD §3.1 & §8 (Hôm nay, Lịch, Thống kê, Cài đặt),
/// protected across cold launch and background transitions by LocalAuthentication when enabled.
struct RootTabView: View {
    let container: AppContainer
    @State private var selectedTab: DailyTab = .today
    @State private var deepLinkNoteDateKey: String?
    @State private var hasRequestedInitialUnlock: Bool = false
    @Environment(\.scenePhase) private var scenePhase

    private var isBiometricProtectionEnabled: Bool {
        container.settings?.biometricLockEnabled ?? false
    }

    private var shouldCoverContent: Bool {
        container.launchState == .ready &&
            (container.biometricAuth.isLocked || container.biometricAuth.isPrivacyShieldVisible)
    }

    var body: some View {
        ZStack {
            Group {
                if container.launchState == .ready, let repository = container.repository {
                    TabView(selection: $selectedTab) {
                        TodayView(
                            repository: repository,
                            clock: container.clock,
                            localization: container.localization
                        )
                        .tabItem {
                            Label(
                                container.localization.string("tab.today"),
                                systemImage: selectedTab == .today ? "checkmark.circle.fill" : "checkmark.circle"
                            )
                        }
                        .tag(DailyTab.today)

                        CalendarTabView(
                            repository: repository,
                            clock: container.clock,
                            localization: container.localization
                        )
                        .tabItem {
                            Label(
                                container.localization.string("tab.calendar"),
                                systemImage: "calendar"
                            )
                        }
                        .tag(DailyTab.calendar)

                        StatisticsView(
                            repository: repository,
                            clock: container.clock,
                            localization: container.localization
                        )
                        .tabItem {
                            Label(
                                container.localization.string("tab.stats"),
                                systemImage: selectedTab == .statistics ? "chart.bar.fill" : "chart.bar"
                            )
                        }
                        .tag(DailyTab.statistics)

                        SettingsView(container: container)
                            .tabItem {
                                Label(
                                    container.localization.string("tab.settings"),
                                    systemImage: selectedTab == .settings ? "gearshape.fill" : "gearshape"
                                )
                            }
                            .tag(DailyTab.settings)
                    }
                    .tint(DailyColors.primary)
                    .preferredColorScheme(container.settings?.theme.colorScheme)
                    .allowsHitTesting(!shouldCoverContent)
                    .accessibilityHidden(shouldCoverContent)
                    .fullScreenCover(
                        isPresented: Binding(
                            get: { deepLinkNoteDateKey != nil && !shouldCoverContent },
                            set: { if !$0 { deepLinkNoteDateKey = nil } }
                        )
                    ) {
                        if let dateKey = deepLinkNoteDateKey {
                            NoteEditorView(
                                dateKey: dateKey,
                                repository: repository,
                                clock: container.clock,
                                localization: container.localization
                            )
                        }
                    }
                    .onChange(of: repository.dataRevision) { _, _ in
                        container.syncReminders()
                        container.syncWidgets()
                    }
                    .onChange(of: container.reminderScheduler.pendingDeepLink) { _, _ in
                        consumeDeepLinkIfUnlocked()
                    }
                    .onChange(of: container.biometricAuth.isLocked) { _, isLocked in
                        if !isLocked {
                            consumeDeepLinkIfUnlocked()
                        }
                    }
                } else {
                    StoreErrorView(localization: container.localization) {
                        container.initializeStore()
                    }
                }
            }

            if shouldCoverContent {
                BiometricLockView(
                    authService: container.biometricAuth,
                    localization: container.localization,
                    isPrivacyShieldOnly: container.biometricAuth.isPrivacyShieldVisible && !container.biometricAuth.isLocked,
                    onRequestUnlock: {
                        requestBiometricUnlock()
                    }
                )
                .preferredColorScheme(container.settings?.theme.colorScheme)
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .environment(\.locale, container.localization.language.locale)
        .task {
            guard !hasRequestedInitialUnlock else { return }
            hasRequestedInitialUnlock = true
            if container.launchState == .ready, container.biometricAuth.isLocked {
                requestBiometricUnlock()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            container.biometricAuth.handleScenePhaseChange(
                isActive: newPhase == .active,
                isInactive: newPhase == .inactive,
                isBackground: newPhase == .background,
                isProtectionEnabled: isBiometricProtectionEnabled
            )

            if newPhase == .active {
                if container.launchState == .storeInitializationFailed {
                    container.initializeStore()
                } else {
                    container.syncReminders()
                    container.syncWidgets()
                    if container.biometricAuth.isLocked {
                        requestBiometricUnlock()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            container.syncReminders()
            container.syncWidgets()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            container.syncReminders()
            container.syncWidgets()
        }
        .onOpenURL { url in
            guard url.scheme == "daily", url.host == "today" else { return }
            selectedTab = .today
        }
    }

    private func requestBiometricUnlock() {
        Task {
            _ = await container.biometricAuth.unlock(
                localizedReason: container.localization.string("security.reason_unlock")
            )
        }
    }

    private func consumeDeepLinkIfUnlocked() {
        guard !container.biometricAuth.isLocked,
              let link = container.reminderScheduler.consumeDeepLink() else { return }
        selectedTab = .today
        if link == .openTodayNotePrompt {
            // PRD §13.3: always resolves to today, never auto-saves or auto-checks-in
            deepLinkNoteDateKey = DateKeyService.todayKey(clock: container.clock)
        }
    }
}
