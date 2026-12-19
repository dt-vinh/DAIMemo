import React from 'react';
import { AlertTriangle, Fingerprint, ScanFace, Shield } from 'lucide-react';
import type { AppLanguage, BiometricHardwareMode, DailyStoreState } from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';
import { getBiometricDisplayName } from './BiometricLockOverlay';

interface SecuritySettingsSectionProps {
  store: DailyStoreState;
  hardware: BiometricHardwareMode;
  lang: AppLanguage;
  isPhoneDark: boolean;
  errorMessage: string | null;
  onRequestToggle: (nextEnabled: boolean) => void;
}

export function SecuritySettingsSection({
  store,
  hardware,
  lang,
  isPhoneDark,
  errorMessage,
  onRequestToggle,
}: SecuritySettingsSectionProps) {
  const t = STRINGS[lang];
  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const destructiveText = isPhoneDark ? 'text-[#E56B6B]' : 'text-[#A63636]';

  const enabled = store.settings.biometricLockEnabled;
  const unavailableToEnable = hardware === 'unavailable' && !enabled;
  const Icon =
    hardware === 'faceID' ? ScanFace : hardware === 'touchID' ? Fingerprint : Shield;

  const toggleTitle = `${t.securityLockTogglePrefix} ${getBiometricDisplayName(hardware, lang)}`;

  return (
    <div>
      <p className={`mb-2 px-1 text-xs font-semibold ${mutedText}`}>{t.sectionSecurity}</p>
      <div className={`divide-y divide-black/6 rounded-[16px] dark:divide-white/8 ${cardSurface}`}>
        <div className="flex items-center justify-between gap-3 px-4 py-3">
          <div className="flex min-w-0 items-center gap-2.5">
            <Icon className={`h-4 w-4 shrink-0 ${unavailableToEnable ? mutedText : primaryText}`} />
            <div className="min-w-0">
              <p className="truncate text-sm font-medium">{toggleTitle}</p>
              {unavailableToEnable && (
                <p className={`text-[11px] ${mutedText}`}>{t.securityHardwareUnavailableHint}</p>
              )}
            </div>
          </div>

          <button
            type="button"
            role="switch"
            aria-checked={enabled}
            aria-label={toggleTitle}
            data-testid="settings-biometric-toggle"
            disabled={unavailableToEnable}
            onClick={() => onRequestToggle(!enabled)}
            className={`relative inline-flex h-7 w-12 shrink-0 items-center rounded-full transition-colors disabled:opacity-40 ${
              enabled
                ? isPhoneDark
                  ? 'bg-[#22A06B]'
                  : 'bg-[#167854]'
                : isPhoneDark
                  ? 'bg-[#3A3F3D]'
                  : 'bg-[#D6DCD9]'
            }`}
          >
            <span
              className={`inline-block h-5 w-5 transform rounded-full bg-white shadow transition-transform ${
                enabled ? 'translate-x-6' : 'translate-x-1'
              }`}
            />
          </button>
        </div>

        {errorMessage && (
          <div
            data-testid="settings-biometric-error"
            role="alert"
            className={`flex items-start gap-2 px-4 py-2.5 text-xs font-medium ${destructiveText}`}
          >
            <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
            <span className="leading-snug">{errorMessage}</span>
          </div>
        )}
      </div>
      <p className={`mt-2 px-1 text-xs leading-relaxed ${mutedText}`}>{t.securityFooter}</p>
    </div>
  );
}
