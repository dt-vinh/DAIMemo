import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Screen S06 – Settings (V1.1 Scope): Appearance, Language, Local Check-in & Note Reminders (F07–08),
/// Local-only privacy info, tracking start date, and app version/build.
struct SettingsView: View {
    let container: AppContainer
    @State private var errorMessage: String?

    private var localization: LocalizationService { container.localization }
    private var currentTheme: AppTheme { container.settings?.theme ?? .system }
    private var currentLanguage: AppLanguage { container.settings?.language ?? .vi }

    private var checkInReminderEnabled: Bool { container.settings?.checkInReminderEnabled ?? false }
    private var checkInHour: Int { container.settings?.checkInReminderHour ?? 8 }
    private var checkInMinute: Int { container.settings?.checkInReminderMinute ?? 0 }

    private var noteReminderEnabled: Bool { container.settings?.noteReminderEnabled ?? false }
    private var noteHour: Int { container.settings?.noteReminderHour ?? 21 }
    private var noteMinute: Int { container.settings?.noteReminderMinute ?? 0 }
    private var biometricLockEnabled: Bool { container.settings?.biometricLockEnabled ?? false }
    private var biometricLabel: String {
        localization.string(container.biometricAuth.biometricKind.localizationKey)
    }

    private var versionSummary: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "2"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(DailyTypography.footnote)
                            .foregroundStyle(DailyColors.destructive)
                    }
                }

                Section(localization.string("settings.section_interface")) {
                    Picker(
                        localization.string("settings.appearance"),
                        selection: Binding(
                            get: { currentTheme },
                            set: { newTheme in
                                do {
                                    try container.updateTheme(newTheme)
                                    errorMessage = nil
                                } catch {
                                    errorMessage = localization.string("msg.save_error")
                                }
                            }
                        )
                    ) {
                        Text(localization.string("settings.appearance_system")).tag(AppTheme.system)
                        Text(localization.string("settings.appearance_light")).tag(AppTheme.light)
                        Text(localization.string("settings.appearance_dark")).tag(AppTheme.dark)
                    }
                    .accessibilityIdentifier("settings_appearance_picker")

                    Picker(
                        localization.string("settings.language"),
                        selection: Binding(
                            get: { currentLanguage },
                            set: { newLang in
                                do {
                                    try container.updateLanguage(newLang)
                                    errorMessage = nil
                                } catch {
                                    errorMessage = localization.string("msg.save_error")
                                }
                            }
                        )
                    ) {
                        Text(localization.string("settings.language_vi")).tag(AppLanguage.vi)
                        Text(localization.string("settings.language_en")).tag(AppLanguage.en)
                    }
                    .accessibilityIdentifier("settings_language_picker")
                }

                // V1.1 Local Reminders (PRD §9 & §13.3)
                Section {
                    Toggle(
                        localization.string("reminder.checkin_title"),
                        isOn: Binding(
                            get: { checkInReminderEnabled },
                            set: { enabled in
                                saveReminders(
                                    checkInEnabled: enabled,
                                    checkInHour: checkInHour,
                                    checkInMinute: checkInMinute,
                                    noteEnabled: noteReminderEnabled,
                                    noteHour: noteHour,
                                    noteMinute: noteMinute
                                )
                            }
                        )
                    )
                    .tint(DailyColors.primary)
                    .accessibilityIdentifier("settings_checkin_reminder_toggle")

                    if checkInReminderEnabled {
                        DatePicker(
                            localization.string("reminder.time_label"),
                            selection: timeBinding(hour: checkInHour, minute: checkInMinute) { h, m in
                                saveReminders(
                                    checkInEnabled: checkInReminderEnabled,
                                    checkInHour: h,
                                    checkInMinute: m,
                                    noteEnabled: noteReminderEnabled,
                                    noteHour: noteHour,
                                    noteMinute: noteMinute
                                )
                            },
                            displayedComponents: .hourAndMinute
                        )
                    }

                    Toggle(
                        localization.string("reminder.note_title"),
                        isOn: Binding(
                            get: { noteReminderEnabled },
                            set: { enabled in
                                saveReminders(
                                    checkInEnabled: checkInReminderEnabled,
                                    checkInHour: checkInHour,
                                    checkInMinute: checkInMinute,
                                    noteEnabled: enabled,
                                    noteHour: noteHour,
                                    noteMinute: noteMinute
                                )
                            }
                        )
                    )
                    .tint(DailyColors.primary)
                    .accessibilityIdentifier("settings_note_reminder_toggle")

                    if noteReminderEnabled {
                        DatePicker(
                            localization.string("reminder.time_label"),
                            selection: timeBinding(hour: noteHour, minute: noteMinute) { h, m in
                                saveReminders(
                                    checkInEnabled: checkInReminderEnabled,
                                    checkInHour: checkInHour,
                                    checkInMinute: checkInMinute,
                                    noteEnabled: noteReminderEnabled,
                                    noteHour: h,
                                    noteMinute: m
                                )
                            },
                            displayedComponents: .hourAndMinute
                        )
                    }

                    permissionStatusRow
                } header: {
                    Text(localization.string("reminder.section_title"))
                } footer: {
                    Text(localization.string("reminder.footer"))
                        .font(DailyTypography.footnote)
                        .foregroundStyle(DailyColors.textSecondary)
                }

                // Biometric App Lock (Face ID / Touch ID via LocalAuthentication)
                Section {
                    Toggle(
                        isOn: Binding(
                            get: { biometricLockEnabled },
                            set: { nextEnabled in
                                toggleBiometricLock(nextEnabled)
                            }
                        )
                    ) {
                        Label(
                            localization.string("security.lock_toggle", biometricLabel),
                            systemImage: container.biometricAuth.biometricKind.systemImageName
                        )
                    }
                    .tint(DailyColors.primary)
                    .disabled(
                        container.biometricAuth.isAuthenticating ||
                        (!biometricLockEnabled &&
                         !container.biometricAuth.isBiometricsAvailable &&
                         !container.biometricAuth.isDeviceAuthenticationAvailable)
                    )
                    .accessibilityIdentifier("settings_biometric_lock_toggle")

                    if !container.biometricAuth.isBiometricsAvailable &&
                        !container.biometricAuth.isDeviceAuthenticationAvailable {
                        Text(localization.string("security.error_unavailable"))
                            .font(DailyTypography.footnote)
                            .foregroundStyle(DailyColors.textSecondary)
                    } else if let authErrorKey = container.biometricAuth.lastErrorKey {
                        Text(localization.string(authErrorKey))
                            .font(DailyTypography.footnote)
                            .foregroundStyle(DailyColors.destructive)
                    }
                } header: {
                    Text(localization.string("security.section_title"))
                } footer: {
                    Text(localization.string("security.footer", biometricLabel))
                        .font(DailyTypography.footnote)
                        .foregroundStyle(DailyColors.textSecondary)
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(localization.string("settings.storage_title"))
                            .font(DailyTypography.body.weight(.medium))
                            .foregroundStyle(DailyColors.textPrimary)
                        Text(localization.string("settings.storage_subtitle"))
                            .font(DailyTypography.footnote)
                            .foregroundStyle(DailyColors.textSecondary)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(localization.string("settings.privacy_title"))
                            .font(DailyTypography.body.weight(.medium))
                            .foregroundStyle(DailyColors.textPrimary)
                        Text(localization.string("settings.privacy_subtitle"))
                            .font(DailyTypography.footnote)
                            .foregroundStyle(DailyColors.textSecondary)
                    }
                    .padding(.vertical, 2)

                    if let startDate = container.settings?.trackingStartDate {
                        HStack {
                            Text(localization.string("settings.tracking_since"))
                                .foregroundStyle(DailyColors.textPrimary)
                            Spacer()
                            Text(DailyDateFormatter.formattedShortDate(
                                dateKey: startDate,
                                language: localization.language
                            ))
                            .font(DailyTypography.subheadline.monospacedDigit())
                            .foregroundStyle(DailyColors.textSecondary)
                        }
                    }

                    HStack {
                        Text(localization.string("settings.version"))
                            .foregroundStyle(DailyColors.textPrimary)
                        Spacer()
                        Text(versionSummary)
                            .font(DailyTypography.subheadline.monospacedDigit())
                            .foregroundStyle(DailyColors.textSecondary)
                    }
                } header: {
                    Text(localization.string("settings.section_data"))
                } footer: {
                    Text(localization.string("settings.footer_note"))
                        .font(DailyTypography.footnote)
                        .foregroundStyle(DailyColors.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(DailyColors.background.ignoresSafeArea())
            .navigationTitle(localization.string("settings.title"))
            .task {
                _ = await container.reminderScheduler.refreshPermissionStatus()
                container.biometricAuth.refreshHardwareAvailability()
            }
        }
    }

    @ViewBuilder
    private var permissionStatusRow: some View {
        switch container.reminderScheduler.permissionState {
        case .authorized:
            Label(
                localization.string("reminder.permission_granted"),
                systemImage: "bell.badge.fill"
            )
            .font(DailyTypography.footnote.weight(.medium))
            .foregroundStyle(DailyColors.primary)

        case .notDetermined:
            Text(localization.string("reminder.permission_not_asked"))
                .font(DailyTypography.footnote)
                .foregroundStyle(DailyColors.textSecondary)

        case .denied:
            VStack(alignment: .leading, spacing: 8) {
                Label(
                    localization.string("msg.reminder_permission_denied"),
                    systemImage: "bell.slash.fill"
                )
                .font(DailyTypography.footnote.weight(.medium))
                .foregroundStyle(DailyColors.destructive)

                Button(localization.string("reminder.open_ios_settings")) {
                    #if canImport(UIKit)
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    #endif
                }
                .font(DailyTypography.footnote.weight(.semibold))
                .foregroundStyle(DailyColors.primary)
            }
            .padding(.vertical, 2)
        }
    }

    private func timeBinding(hour: Int, minute: Int, onChange: @escaping (Int, Int) -> Void) -> Binding<Date> {
        Binding(
            get: {
                let cal = Calendar.current
                return cal.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                onChange(comps.hour ?? hour, comps.minute ?? minute)
            }
        )
    }

    private func saveReminders(
        checkInEnabled: Bool,
        checkInHour: Int,
        checkInMinute: Int,
        noteEnabled: Bool,
        noteHour: Int,
        noteMinute: Int
    ) {
        do {
            try container.updateReminders(
                checkInEnabled: checkInEnabled,
                checkInHour: checkInHour,
                checkInMinute: checkInMinute,
                noteEnabled: noteEnabled,
                noteHour: noteHour,
                noteMinute: noteMinute
            )
            errorMessage = nil
        } catch {
            errorMessage = localization.string("msg.save_error")
        }
    }

    private func toggleBiometricLock(_ nextEnabled: Bool) {
        Task {
            do {
                _ = try await container.setBiometricLockEnabled(nextEnabled)
                errorMessage = nil
            } catch {
                errorMessage = localization.string("msg.save_error")
            }
        }
    }
}

#Preview("Settings V1.1") {
    SettingsView(container: AppContainer.preview)
}
