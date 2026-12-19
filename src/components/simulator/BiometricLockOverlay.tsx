import React from 'react';
import { AlertTriangle, Fingerprint, Lock, ScanFace, Shield } from 'lucide-react';
import type { AppLanguage, BiometricHardwareMode } from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';

interface BiometricLockOverlayProps {
  isLocked: boolean;
  isPrivacyShieldVisible: boolean;
  hardware: BiometricHardwareMode;
  lang: AppLanguage;
  isPhoneDark: boolean;
  errorMessage: string | null;
  onUnlock: () => void;
}

export function getBiometricDisplayName(
  hardware: BiometricHardwareMode,
  lang: AppLanguage
): string {
  const t = STRINGS[lang];
  if (hardware === 'faceID') return t.biometricFaceID;
  if (hardware === 'touchID') return t.biometricTouchID;
  return t.biometricGeneric;
}

export function BiometricLockOverlay({
  isLocked,
  isPrivacyShieldVisible,
  hardware,
  lang,
  isPhoneDark,
  errorMessage,
  onUnlock,
}: BiometricLockOverlayProps) {
  if (!isLocked && !isPrivacyShieldVisible) return null;

  const t = STRINGS[lang];
  const phoneBg = isPhoneDark ? 'bg-[#121212] text-[#F2F5F4]' : 'bg-[#F6F7F6] text-[#202927]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const primaryBg = isPhoneDark ? 'bg-[#22A06B] text-white' : 'bg-[#167854] text-white';
  const primarySoftBg = isPhoneDark ? 'bg-[#16382B]' : 'bg-[#E7F3EE]';
  const destructiveBox = isPhoneDark
    ? 'bg-[#3A1D1D] text-[#E56B6B] border-[#E56B6B]/25'
    : 'bg-[#FDECEC] text-[#A63636] border-[#A63636]/25';

  const Icon =
    hardware === 'faceID' ? ScanFace : hardware === 'touchID' ? Fingerprint : Shield;

  const unlockButtonLabel =
    hardware === 'unavailable'
      ? t.securityUnlockFallbackCta
      : `${t.securityUnlockCtaPrefix} ${getBiometricDisplayName(hardware, lang)}`;

  return (
    <div
      data-testid="biometric-lock-overlay"
      role="dialog"
      aria-modal="true"
      aria-label={t.securityLockedTitle}
      className={`absolute inset-x-0 bottom-0 top-11 z-40 flex flex-col items-center justify-between px-6 pb-8 pt-14 text-center ${phoneBg}`}
    >
      <div className="flex flex-1 flex-col items-center justify-center">
        <div
          className={`flex h-20 w-20 items-center justify-center rounded-[24px] ${primarySoftBg}`}
        >
          {isLocked ? (
            <Icon className={`h-10 w-10 ${primaryText}`} />
          ) : (
            <Lock className={`h-9 w-9 ${primaryText}`} />
          )}
        </div>

        <h2 className="mt-6 text-[24px] font-bold tracking-tight">
          {isLocked ? t.securityLockedTitle : 'Daily'}
        </h2>
        <p className={`mt-2 max-w-[260px] text-sm leading-relaxed ${mutedText}`}>
          {isLocked ? t.securityLockedSubtitle : t.securityPrivacyShieldSubtitle}
        </p>

        {isLocked && errorMessage && (
          <div
            data-testid="biometric-lock-error"
            role="alert"
            className={`mt-5 flex w-full max-w-[290px] items-start gap-2 rounded-[14px] border px-3.5 py-2.5 text-left text-xs font-medium ${destructiveBox}`}
          >
            <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
            <span className="leading-snug">{errorMessage}</span>
          </div>
        )}
      </div>

      {isLocked && (
        <div className="w-full">
          <button
            type="button"
            data-testid="biometric-unlock-button"
            onClick={onUnlock}
            className={`flex min-h-[48px] w-full items-center justify-center gap-2 rounded-[14px] px-4 text-sm font-semibold transition-transform active:scale-[0.98] ${primaryBg}`}
          >
            <Icon className="h-4 w-4" />
            <span>{unlockButtonLabel}</span>
          </button>
        </div>
      )}
    </div>
  );
}

interface BiometricAuthPromptModalProps {
  open: boolean;
  enabling: boolean;
  hardware: BiometricHardwareMode;
  lang: AppLanguage;
  isPhoneDark: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}

export function BiometricAuthPromptModal({
  open,
  enabling,
  hardware,
  lang,
  isPhoneDark,
  onConfirm,
  onCancel,
}: BiometricAuthPromptModalProps) {
  if (!open) return null;

  const t = STRINGS[lang];
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const primarySoftBg = isPhoneDark ? 'bg-[#16382B]' : 'bg-[#E7F3EE]';
  const Icon =
    hardware === 'faceID' ? ScanFace : hardware === 'touchID' ? Fingerprint : Shield;

  return (
    <div
      data-testid="biometric-auth-prompt"
      role="dialog"
      aria-modal="true"
      aria-label={t.securityPromptTitle}
      className="absolute inset-0 z-50 flex items-center justify-center bg-black/50 p-6 backdrop-blur-[2px]"
    >
      <div
        className={`w-full max-w-[290px] overflow-hidden rounded-2xl text-center shadow-2xl ${
          isPhoneDark ? 'bg-[#252827] text-white' : 'bg-white text-[#202927]'
        }`}
      >
        <div className="px-5 py-5">
          <div
            className={`mx-auto flex h-12 w-12 items-center justify-center rounded-2xl ${primarySoftBg}`}
          >
            <Icon className={`h-6 w-6 ${primaryText}`} />
          </div>
          <p className="mt-3 text-[15px] font-semibold">
            {getBiometricDisplayName(hardware, lang)}
          </p>
          <p className={`mt-1.5 text-xs leading-relaxed ${mutedText}`}>
            {enabling ? t.securityPromptReasonEnable : t.securityPromptReasonDisable}
          </p>
        </div>

        <div className="grid grid-cols-2 border-t border-black/10 dark:border-white/10">
          <button
            type="button"
            data-testid="biometric-prompt-cancel"
            onClick={onCancel}
            className="min-h-[44px] border-r border-black/10 text-sm font-medium dark:border-white/10"
          >
            {t.cancel}
          </button>
          <button
            type="button"
            data-testid="biometric-prompt-confirm"
            onClick={onConfirm}
            className={`min-h-[44px] text-sm font-semibold ${primaryText}`}
          >
            {t.securityAuthenticateCta}
          </button>
        </div>
      </div>
    </div>
  );
}
