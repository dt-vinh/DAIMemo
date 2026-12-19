import React from 'react';

interface ArchitectureGuideViewProps {
  onOpenSwiftFile: (path: string) => void;
}

export function ArchitectureGuideView({ onOpenSwiftFile }: ArchitectureGuideViewProps) {
  return (
    <div className="flex flex-col gap-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight text-[#202927] dark:text-[#F2F5F4]">
          Architecture, Data Model & Xcode Build Guide
        </h1>
        <p className="mt-1 text-sm text-[#5C6B67] dark:text-[#9EABA7]">
          Native Swift 5.9 · SwiftUI · Swift Observation · SwiftData (Offline iOS 17+) · Zero third-party dependencies
        </p>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        {/* 1. Screen Inventory & Navigation Flow */}
        <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
            01. V1.0 Screen Inventory & Navigation Flow
          </h2>
          <p className="mt-1 text-xs text-[#5C6B67] dark:text-[#9EABA7]">
            Strict 3-tab MVP TabView matching PRD §3.1. No login or mandatory onboarding gate.
          </p>
          <ul className="mt-4 space-y-2.5 text-xs text-[#202927] dark:text-[#F2F5F4]">
            <li className="flex justify-between gap-4 border-b border-[#E3E7E5] pb-2 dark:border-[#2E3331]">
              <span>
                <strong>S01 Today</strong> — Inline Check-in card + Today Note preview
              </span>
              <button
                type="button"
                onClick={() => onOpenSwiftFile('Daily/Features/Today/TodayView.swift')}
                className="shrink-0 font-mono text-[#167854] underline dark:text-[#22A06B]"
              >
                TodayView.swift
              </button>
            </li>
            <li className="flex justify-between gap-4 border-b border-[#E3E7E5] pb-2 dark:border-[#2E3331]">
              <span>
                <strong>S02 Calendar</strong> — Monthly Monday-first grid + Month/Year picker
              </span>
              <button
                type="button"
                onClick={() => onOpenSwiftFile('Daily/Features/Calendar/CalendarTabView.swift')}
                className="shrink-0 font-mono text-[#167854] underline dark:text-[#22A06B]"
              >
                CalendarTabView.swift
              </button>
            </li>
            <li className="flex justify-between gap-4 border-b border-[#E3E7E5] pb-2 dark:border-[#2E3331]">
              <span>
                <strong>S03 Note Editor</strong> — Locked dateKey, 500ms autosave + flush, drafts
              </span>
              <button
                type="button"
                onClick={() => onOpenSwiftFile('Daily/Features/Notes/NoteEditorView.swift')}
                className="shrink-0 font-mono text-[#167854] underline dark:text-[#22A06B]"
              >
                NoteEditorView.swift
              </button>
            </li>
            <li className="flex justify-between gap-4 border-b border-[#E3E7E5] pb-2 dark:border-[#2E3331]">
              <span>
                <strong>S04 Daily Detail</strong> — Today editable; past check-in read-only; future locked
              </span>
              <button
                type="button"
                onClick={() => onOpenSwiftFile('Daily/Features/DailyDetail/DailyDetailView.swift')}
                className="shrink-0 font-mono text-[#167854] underline dark:text-[#22A06B]"
              >
                DailyDetailView.swift
              </button>
            </li>
            <li className="flex justify-between gap-4">
              <span>
                <strong>S06 Settings</strong> — System/Light/Dark, VI/EN runtime switch, offline privacy
              </span>
              <button
                type="button"
                onClick={() => onOpenSwiftFile('Daily/Features/Settings/SettingsView.swift')}
                className="shrink-0 font-mono text-[#167854] underline dark:text-[#22A06B]"
              >
                SettingsView.swift
              </button>
            </li>
          </ul>
        </section>

        {/* 2. SwiftData Schema */}
        <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
            02. SwiftData Local Schema (PRD §12)
          </h2>
          <p className="mt-1 text-xs text-[#5C6B67] dark:text-[#9EABA7]">
            Configured with <code className="font-mono">cloudKitDatabase: .none</code> and explicit commit/rollback transactions.
          </p>
          <div className="mt-4 space-y-3 text-xs">
            <div className="rounded-xl bg-[#F6F7F6] p-3 dark:bg-[#141615]">
              <p className="font-mono font-semibold text-[#167854] dark:text-[#22A06B]">
                @Model DailyRecord
              </p>
              <p className="mt-1 font-mono text-[11px] leading-relaxed text-[#5C6B67] dark:text-[#9EABA7]">
                id (UUID unique), dateKey (String unique YYYY-MM-DD), isCheckedIn, checkInAt (UTC), checkInTimeZone (IANA), noteTitle?, noteContent?, noteCreatedAt?, noteUpdatedAt?, createdAt, updatedAt
              </p>
            </div>
            <div className="rounded-xl bg-[#F6F7F6] p-3 dark:bg-[#141615]">
              <p className="font-mono font-semibold text-[#A65B16] dark:text-[#E09243]">
                @Model NoteDraft
              </p>
              <p className="mt-1 font-mono text-[11px] leading-relaxed text-[#5C6B67] dark:text-[#9EABA7]">
                dateKey (String unique), title, content, updatedAt — preserves incomplete/emptied edits without mutating committed notes or calendar note indicators.
              </p>
            </div>
            <div className="rounded-xl bg-[#F6F7F6] p-3 dark:bg-[#141615]">
              <p className="font-mono font-semibold text-[#202927] dark:text-[#F2F5F4]">
                @Model UserSettings
              </p>
              <p className="mt-1 font-mono text-[11px] leading-relaxed text-[#5C6B67] dark:text-[#9EABA7]">
                trackingStartDate (independent of DailyRecord), theme (system/light/dark), language (vi/en), schemaVersion (1), plus reserved V1.1 reminder columns.
              </p>
            </div>
          </div>
        </section>

        {/* 3. Building & Testing on macOS */}
        <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
            03. Build & Test on macOS / iPhone
          </h2>
          <pre className="mt-3 overflow-x-auto rounded-xl bg-[#141615] p-3.5 font-mono text-xs leading-relaxed text-[#E5ECE9]">
{`# 1. Open Xcode project directly (Xcode 15.4+ / iOS 17+)
open Daily.xcodeproj

# 2. Or regenerate from project.yml via XcodeGen
xcodegen generate && open Daily.xcodeproj

# 3. Run Unit & UI Tests from CLI
xcodebuild test \\
  -project Daily.xcodeproj \\
  -scheme Daily \\
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro'`}
          </pre>
        </section>

        {/* 4. Honest Environment Limitations */}
        <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
            04. Verification Scope & Environment Notes
          </h2>
          <ul className="mt-3 list-disc space-y-2 pl-4 text-xs leading-relaxed text-[#5C6B67] dark:text-[#9EABA7]">
            <li>
              <strong className="text-[#202927] dark:text-[#F2F5F4]">Linux Build Container:</strong>{' '}
              Because macOS and <code className="font-mono">xcodebuild</code> are not present in this Linux workspace, native Swift compilation and <code className="font-mono">XCTest</code> execution must be run on macOS.
            </li>
            <li>
              <strong className="text-[#202927] dark:text-[#F2F5F4]">Executed Logic Verification:</strong>{' '}
              All PRD business rules (BR-01–BR-10) and acceptance criteria (AC01–AC26) are verified deterministically via <code className="font-mono">node:test</code> in <code className="font-mono">src/core/dailyEngine.test.ts</code> and end-to-end inside the interactive simulator.
            </li>
            <li>
              <strong className="text-[#202927] dark:text-[#F2F5F4]">Physical Device Sign-off:</strong>{' '}
              AC21 (iOS reboot persistence), AC27 (hardware VoiceOver rotor & XXL Dynamic Type), and 1024×1024 AppIcon artwork require a final macOS / iPhone QA pass before TestFlight submission.
            </li>
          </ul>
        </section>
      </div>
    </div>
  );
}
