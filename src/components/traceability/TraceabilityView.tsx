import React, { useState } from 'react';
import {
  ACCEPTANCE_CRITERIA_MATRIX,
  BUSINESS_RULES_MATRIX,
  FEATURES_MATRIX,
  RESOLVED_CONFLICTS,
} from '../../data/traceabilityData';

type TraceSection = 'ac' | 'br' | 'features' | 'conflicts';

interface TraceabilityViewProps {
  onOpenSwiftFile: (path: string) => void;
}

export function TraceabilityView({ onOpenSwiftFile }: TraceabilityViewProps) {
  const [section, setSection] = useState<TraceSection>('ac');

  return (
    <div className="flex flex-col gap-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#202927] dark:text-[#F2F5F4]">
            PRD Requirements Traceability Matrix
          </h1>
          <p className="mt-1 text-sm text-[#5C6B67] dark:text-[#9EABA7]">
            Source of truth: PRD_Daily_Checkin_Notes_iOS_V1.0.pdf · 5 P0 feature groups · 10 business rules · 27 acceptance criteria
          </p>
        </div>

        <div className="flex items-center gap-1 rounded-xl bg-[#EAEFED] p-1 dark:bg-[#1C1E1D]">
          {(
            [
              { id: 'ac' as TraceSection, label: 'AC01–AC27' },
              { id: 'br' as TraceSection, label: 'BR-01–BR-10' },
              { id: 'features' as TraceSection, label: 'F01–F11 Scope' },
              { id: 'conflicts' as TraceSection, label: 'Resolved Conflicts' },
            ] as const
          ).map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setSection(tab.id)}
              className={`min-h-[36px] whitespace-nowrap rounded-lg px-3 py-1.5 text-xs font-medium transition-colors ${
                section === tab.id
                  ? 'bg-white text-[#202927] shadow-xs dark:bg-[#2A2E2C] dark:text-[#F2F5F4]'
                  : 'text-[#5C6B67] hover:text-[#202927] dark:text-[#9EABA7] dark:hover:text-[#F2F5F4]'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {/* AC01-AC27 Table */}
      {section === 'ac' && (
        <div className="overflow-x-auto rounded-2xl border border-[#E3E7E5] bg-white dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="border-b border-[#E3E7E5] text-xs text-[#5C6B67] dark:border-[#2E3331] dark:text-[#9EABA7]">
                <th className="px-4 py-3 font-semibold">AC</th>
                <th className="px-4 py-3 font-semibold">Feature</th>
                <th className="px-4 py-3 font-semibold">Scenario</th>
                <th className="px-4 py-3 font-semibold">Expected Outcome</th>
                <th className="px-4 py-3 font-semibold">Verification</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E3E7E5] text-xs dark:divide-[#2E3331]">
              {ACCEPTANCE_CRITERIA_MATRIX.map((row) => (
                <tr key={row.id} className="text-[#202927] dark:text-[#F2F5F4]">
                  <td className="px-4 py-3 font-mono font-semibold tabular-nums">{row.id}</td>
                  <td className="px-4 py-3 font-mono text-[#5C6B67] dark:text-[#9EABA7]">
                    {row.feature}
                  </td>
                  <td className="px-4 py-3 font-medium">{row.scenario}</td>
                  <td className="px-4 py-3 text-[#5C6B67] dark:text-[#9EABA7]">{row.expected}</td>
                  <td className="px-4 py-3 whitespace-nowrap">
                    <span
                      className={
                        row.nodeVerified
                          ? 'font-medium text-[#167854] dark:text-[#22A06B]'
                          : 'text-[#A65B16] dark:text-[#E09243]'
                      }
                    >
                      {row.nodeVerified ? 'Engine Tested + XCTest' : 'Device QA Required'}
                    </span>
                    <span className="mx-1.5 text-[#5C6B67]">·</span>
                    <span className="font-mono text-[11px] text-[#5C6B67] dark:text-[#9EABA7]">
                      {row.swiftTest}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* BR-01..BR-10 Table */}
      {section === 'br' && (
        <div className="overflow-x-auto rounded-2xl border border-[#E3E7E5] bg-white dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="border-b border-[#E3E7E5] text-xs text-[#5C6B67] dark:border-[#2E3331] dark:text-[#9EABA7]">
                <th className="px-4 py-3 font-semibold">Rule</th>
                <th className="px-4 py-3 font-semibold">Requirement</th>
                <th className="px-4 py-3 font-semibold">Swift Enforcement</th>
                <th className="px-4 py-3 font-semibold">Source File</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E3E7E5] text-xs dark:divide-[#2E3331]">
              {BUSINESS_RULES_MATRIX.map((row) => (
                <tr key={row.id} className="text-[#202927] dark:text-[#F2F5F4]">
                  <td className="px-4 py-3 font-mono font-semibold">{row.id}</td>
                  <td className="px-4 py-3">{row.summary}</td>
                  <td className="px-4 py-3 text-[#5C6B67] dark:text-[#9EABA7]">
                    {row.enforcement}
                  </td>
                  <td className="px-4 py-3">
                    <button
                      type="button"
                      onClick={() => onOpenSwiftFile(row.swiftFile)}
                      className="font-mono text-left text-[#167854] underline hover:opacity-80 dark:text-[#22A06B]"
                    >
                      {row.swiftFile.split('/').pop()}
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Features Matrix */}
      {section === 'features' && (
        <div className="overflow-x-auto rounded-2xl border border-[#E3E7E5] bg-white dark:border-[#2E3331] dark:bg-[#1C1E1D]">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="border-b border-[#E3E7E5] text-xs text-[#5C6B67] dark:border-[#2E3331] dark:text-[#9EABA7]">
                <th className="px-4 py-3 font-semibold">ID</th>
                <th className="px-4 py-3 font-semibold">Feature</th>
                <th className="px-4 py-3 font-semibold">Priority</th>
                <th className="px-4 py-3 font-semibold">Status</th>
                <th className="px-4 py-3 font-semibold">Swift Files</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E3E7E5] text-xs dark:divide-[#2E3331]">
              {FEATURES_MATRIX.map((row) => (
                <tr key={row.id} className="text-[#202927] dark:text-[#F2F5F4]">
                  <td className="px-4 py-3 font-mono font-semibold">{row.id}</td>
                  <td className="px-4 py-3 font-medium">{row.name}</td>
                  <td className="px-4 py-3 font-mono">{row.priority}</td>
                  <td className="px-4 py-3">
                    <span
                      className={
                        row.status === 'Implemented'
                          ? 'font-medium text-[#167854] dark:text-[#22A06B]'
                          : 'text-[#5C6B67] dark:text-[#9EABA7]'
                      }
                    >
                      {row.status}
                    </span>
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex flex-wrap gap-2">
                      {row.swiftFiles.map((file) => (
                        <button
                          key={file}
                          type="button"
                          onClick={() => onOpenSwiftFile(file)}
                          className="font-mono text-[#167854] underline hover:opacity-80 dark:text-[#22A06B]"
                        >
                          {file.split('/').pop()}
                        </button>
                      ))}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Resolved Conflicts */}
      {section === 'conflicts' && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {RESOLVED_CONFLICTS.map((item) => (
            <article
              key={item.topic}
              className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]"
            >
              <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
                {item.topic}
              </h2>
              <dl className="mt-3 space-y-2 text-xs">
                <div>
                  <dt className="font-semibold text-[#5C6B67] dark:text-[#9EABA7]">Master Prompt</dt>
                  <dd className="mt-0.5 text-[#202927] dark:text-[#F2F5F4]">{item.masterPrompt}</dd>
                </div>
                <div>
                  <dt className="font-semibold text-[#5C6B67] dark:text-[#9EABA7]">PRD V1.0</dt>
                  <dd className="mt-0.5 text-[#202927] dark:text-[#F2F5F4]">{item.prdSource}</dd>
                </div>
                <div className="border-t border-[#E3E7E5] pt-2 dark:border-[#2E3331]">
                  <dt className="font-semibold text-[#167854] dark:text-[#22A06B]">Resolution</dt>
                  <dd className="mt-0.5 text-[#202927] dark:text-[#F2F5F4]">{item.resolution}</dd>
                </div>
              </dl>
            </article>
          ))}
        </div>
      )}
    </div>
  );
}
