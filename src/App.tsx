import React, { useEffect, useState } from 'react';
import { Download } from 'lucide-react';
import {
  createFreshStore,
  createPrdDemoStore,
  migrateStoreToV11,
  updateSettings,
  type BiometricHardwareMode,
  type DailyStoreState,
  type NotificationPermissionStatus,
  type ReminderKind,
  type VirtualClock,
} from './core/dailyEngine';
import { IPhoneSimulator } from './components/simulator/IPhoneSimulator';
import { QaInspectorPanel } from './components/simulator/QaInspectorPanel';
import { SourceExplorerView } from './components/explorer/SourceExplorerView';
import { TraceabilityView } from './components/traceability/TraceabilityView';
import { ArchitectureGuideView } from './components/architecture/ArchitectureGuideView';
import { downloadAllSwiftBundle, XCODE_PROJECT_FILES } from './data/xcodeFiles';

type WorkspaceTab = 'simulator' | 'source' | 'traceability' | 'architecture';

const STORAGE_KEY = 'daily_ios_v1_store_v1';

function getInitialClock(): VirtualClock {
  const tz =
    typeof Intl !== 'undefined'
      ? Intl.DateTimeFormat().resolvedOptions().timeZone || 'Asia/Ho_Chi_Minh'
      : 'Asia/Ho_Chi_Minh';
  return { nowMs: Date.now(), timeZone: tz };
}

const APP_ICON_URL = '/src/assets/images/daily_ios_app_icon_1797667369947.jpg';

function loadPersistedStore(clock: VirtualClock): DailyStoreState {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (!raw) {
      const fresh = createFreshStore(clock);
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(fresh));
      return fresh;
    }
    const parsed = JSON.parse(raw) as Partial<DailyStoreState>;
    if (parsed && parsed.settings && parsed.records && parsed.drafts) {
      const migrated = migrateStoreToV11(parsed, clock);
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(migrated));
      return migrated;
    }
  } catch {
    // Fall back to fresh store if localStorage is unavailable
  }
  return createFreshStore(clock);
}

export default function App() {
  const [workspaceTab, setWorkspaceTab] = useState<WorkspaceTab>('simulator');
  const [selectedSourcePath, setSelectedSourcePath] = useState<string>(
    'Daily/Core/Repositories/SwiftDataDailyRepository.swift'
  );

  const [clock, setClock] = useState<VirtualClock>(() => getInitialClock());
  const [store, setStore] = useState<DailyStoreState>(() => loadPersistedStore(getInitialClock()));
  const [simulateCommitFailure, setSimulateCommitFailure] = useState(false);
  const [simulateStoreInitFailure, setSimulateStoreInitFailure] = useState(false);
  const [hostPrefersDark, setHostPrefersDark] = useState(false);
  const [pendingReminderTap, setPendingReminderTap] = useState<{
    id: number;
    kind: ReminderKind;
  } | null>(null);
  const [biometricHardware, setBiometricHardware] = useState<BiometricHardwareMode>('faceID');
  const [biometricOutcome, setBiometricOutcome] = useState<'succeed' | 'fail'>('succeed');
  const [backgroundRelockSignal, setBackgroundRelockSignal] = useState(0);

  // Sync host color scheme preference
  useEffect(() => {
    const media = window.matchMedia?.('(prefers-color-scheme: dark)');
    if (!media) return;
    setHostPrefersDark(media.matches);
    const handler = (e: MediaQueryListEvent) => setHostPrefersDark(e.matches);
    media.addEventListener('change', handler);
    return () => media.removeEventListener('change', handler);
  }, []);

  // Sync Tailwind dark class with user's chosen app theme so workbench & simulator stay harmonious
  useEffect(() => {
    const isDark =
      store.settings.theme === 'dark' ||
      (store.settings.theme === 'system' && hostPrefersDark);
    document.documentElement.classList.toggle('dark', isDark);
  }, [store.settings.theme, hostPrefersDark]);

  const handleStoreChange = (next: DailyStoreState) => {
    setStore(next);
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore quota errors in browser preview
    }
  };

  const handleShiftDays = (days: number) => {
    setClock((prev) => ({
      ...prev,
      nowMs: prev.nowMs + days * 24 * 60 * 60 * 1000,
    }));
  };

  const handleResetFreshInstall = () => {
    const nowClock = getInitialClock();
    setClock(nowClock);
    const fresh = createFreshStore(nowClock);
    setSimulateCommitFailure(false);
    setSimulateStoreInitFailure(false);
    handleStoreChange(fresh);
  };

  const handleLoadPrdDemo = () => {
    const demo = createPrdDemoStore(clock);
    setSimulateCommitFailure(false);
    setSimulateStoreInitFailure(false);
    handleStoreChange(demo);
  };

  const handleChangeNotificationPermission = (status: NotificationPermissionStatus) => {
    handleStoreChange(updateSettings(store, { notificationPermission: status }));
  };

  const handleSimulateReminderTap = (kind: ReminderKind) => {
    setPendingReminderTap({ id: Date.now(), kind });
  };

  const handleOpenSwiftFile = (path: string) => {
    setSelectedSourcePath(path);
    setWorkspaceTab('source');
  };

  return (
    <div className="min-h-screen bg-[#F6F7F6] text-[#202927] transition-colors duration-200 dark:bg-[#121212] dark:text-[#F2F5F4]">
      {/* Strict 3-Zone Top Navigation Bar */}
      <header className="sticky top-0 z-20 border-b border-[#E3E7E5] bg-white/90 backdrop-blur-md dark:border-[#2E3331] dark:bg-[#171918]/90">
        <div className="mx-auto flex max-w-7xl items-center justify-between gap-8 px-4 py-3.5 sm:px-6">
          {/* Zone 1: Single-line Brand Wordmark */}
          <button
            type="button"
            onClick={() => setWorkspaceTab('simulator')}
            className="shrink-0 whitespace-nowrap text-base font-bold tracking-tight text-[#202927] dark:text-[#F2F5F4]"
          >
            Daily iOS
          </button>

          {/* Zone 2: 4 Clean Single-Line Navigation Links */}
          <nav
            aria-label="Primary Workbench Navigation"
            className="hidden items-center gap-6 md:flex"
          >
            {(
              [
                { id: 'simulator' as WorkspaceTab, label: 'Simulator' },
                { id: 'source' as WorkspaceTab, label: 'Xcode Source' },
                { id: 'traceability' as WorkspaceTab, label: 'Traceability' },
                { id: 'architecture' as WorkspaceTab, label: 'Architecture' },
              ] as const
            ).map((item) => (
              <button
                key={item.id}
                type="button"
                onClick={() => setWorkspaceTab(item.id)}
                className={`shrink-0 whitespace-nowrap border-b-2 py-1 text-sm font-medium transition-colors ${
                  workspaceTab === item.id
                    ? 'border-[#167854] text-[#167854] dark:border-[#22A06B] dark:text-[#22A06B]'
                    : 'border-transparent text-[#5C6B67] hover:text-[#202927] dark:text-[#9EABA7] dark:hover:text-[#F2F5F4]'
                }`}
              >
                {item.label}
              </button>
            ))}
          </nav>

          {/* Zone 3: Single Primary Action */}
          <div className="shrink-0">
            <button
              type="button"
              onClick={downloadAllSwiftBundle}
              className="inline-flex min-h-[38px] shrink-0 items-center gap-2 whitespace-nowrap rounded-xl bg-[#167854] px-4 py-2 text-xs font-semibold text-white transition-colors hover:bg-[#126244] dark:bg-[#22A06B] dark:hover:bg-[#1C8558]"
            >
              <Download className="h-3.5 w-3.5" />
              <span>Export Xcode Bundle</span>
            </button>
          </div>
        </div>

        {/* Mobile Compact Section Switcher */}
        <div className="grid grid-cols-4 gap-1 border-t border-[#E3E7E5] px-3 py-1.5 dark:border-[#2E3331] md:hidden">
          {(
            [
              { id: 'simulator' as WorkspaceTab, label: 'Simulator' },
              { id: 'source' as WorkspaceTab, label: 'Source' },
              { id: 'traceability' as WorkspaceTab, label: 'PRD Map' },
              { id: 'architecture' as WorkspaceTab, label: 'Arch' },
            ] as const
          ).map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => setWorkspaceTab(item.id)}
              className={`min-h-[34px] truncate whitespace-nowrap rounded-lg px-2 py-1 text-center text-xs font-medium ${
                workspaceTab === item.id
                  ? 'bg-[#E7F3EE] text-[#167854] dark:bg-[#16382B] dark:text-[#22A06B]'
                  : 'text-[#5C6B67] dark:text-[#9EABA7]'
              }`}
            >
              {item.label}
            </button>
          ))}
        </div>
      </header>

      {/* Main Content */}
      <main className="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:py-8">
        {workspaceTab === 'simulator' && (
          <div className="flex flex-col gap-6">
            <div className="flex flex-wrap items-center justify-between gap-4">
              <div className="flex items-center gap-3.5">
                <div className="h-12 w-12 shrink-0 overflow-hidden rounded-[12px] bg-[#167854] shadow-sm ring-1 ring-black/10 dark:ring-white/10">
                  <img
                    src={APP_ICON_URL}
                    alt="Daily iOS app icon"
                    referrerPolicy="no-referrer"
                    className="h-full w-full object-cover"
                  />
                </div>
                <div>
                  <h1 className="text-2xl font-bold tracking-tight text-[#202927] dark:text-[#F2F5F4]">
                    Daily Check-in & Notes — V1.1 Interactive Simulator
                  </h1>
                  <p className="mt-0.5 text-sm text-[#5C6B67] dark:text-[#9EABA7]">
                    Native SwiftUI + SwiftData project in /Daily and Daily.xcodeproj · V1.0 MVP + V1.1 Stats, Search & Local Reminders
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setWorkspaceTab('source')}
                className="text-sm font-semibold text-[#167854] hover:underline dark:text-[#22A06B]"
              >
                Inspect {XCODE_PROJECT_FILES.length} Swift & Xcode Files →
              </button>
            </div>

            <div className="grid grid-cols-1 gap-8 lg:grid-cols-12 lg:items-start">
              <div className="lg:sticky lg:top-20 lg:col-span-5">
                <IPhoneSimulator
                  store={store}
                  onStoreChange={handleStoreChange}
                  clock={clock}
                  simulateCommitFailure={simulateCommitFailure}
                  simulateStoreInitFailure={simulateStoreInitFailure}
                  onRetryStoreInit={() => setSimulateStoreInitFailure(false)}
                  hostPrefersDark={hostPrefersDark}
                  pendingReminderTap={pendingReminderTap}
                  biometricHardware={biometricHardware}
                  biometricOutcome={biometricOutcome}
                  backgroundRelockSignal={backgroundRelockSignal}
                />
              </div>

              <div className="lg:col-span-7">
                <QaInspectorPanel
                  store={store}
                  clock={clock}
                  isDark={
                    store.settings.theme === 'dark' ||
                    (store.settings.theme === 'system' && hostPrefersDark)
                  }
                  onShiftDays={handleShiftDays}
                  onChangeTimeZone={(tz) => setClock((prev) => ({ ...prev, timeZone: tz }))}
                  onResetClockToNow={() => setClock(getInitialClock())}
                  simulateCommitFailure={simulateCommitFailure}
                  onToggleCommitFailure={setSimulateCommitFailure}
                  simulateStoreInitFailure={simulateStoreInitFailure}
                  onToggleStoreInitFailure={setSimulateStoreInitFailure}
                  onResetFreshInstall={handleResetFreshInstall}
                  onLoadPrdDemo={handleLoadPrdDemo}
                  onChangeNotificationPermission={handleChangeNotificationPermission}
                  onSimulateReminderTap={handleSimulateReminderTap}
                  biometricHardware={biometricHardware}
                  onChangeBiometricHardware={setBiometricHardware}
                  biometricOutcome={biometricOutcome}
                  onChangeBiometricOutcome={setBiometricOutcome}
                  onSimulateBackgroundRelock={() => setBackgroundRelockSignal((n) => n + 1)}
                  onWidgetTap={() => handleSimulateReminderTap('checkIn')}
                />
              </div>
            </div>
          </div>
        )}

        {workspaceTab === 'source' && (
          <SourceExplorerView
            selectedPath={selectedSourcePath}
            onSelectPath={setSelectedSourcePath}
          />
        )}

        {workspaceTab === 'traceability' && (
          <TraceabilityView onOpenSwiftFile={handleOpenSwiftFile} />
        )}

        {workspaceTab === 'architecture' && (
          <ArchitectureGuideView onOpenSwiftFile={handleOpenSwiftFile} />
        )}
      </main>
    </div>
  );
}
