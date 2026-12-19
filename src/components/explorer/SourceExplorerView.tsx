import React, { useMemo, useState } from 'react';
import { Check, Copy, Download, FileCode2, Folder, Search } from 'lucide-react';
import { XCODE_PROJECT_FILES, type ProjectSourceFile } from '../../data/xcodeFiles';

interface SourceExplorerViewProps {
  selectedPath: string;
  onSelectPath: (path: string) => void;
}

export function SourceExplorerView({ selectedPath, onSelectPath }: SourceExplorerViewProps) {
  const [query, setQuery] = useState('');
  const [copied, setCopied] = useState(false);

  const filteredFiles = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return XCODE_PROJECT_FILES;
    return XCODE_PROJECT_FILES.filter(
      (f) => f.path.toLowerCase().includes(q) || f.content.toLowerCase().includes(q)
    );
  }, [query]);

  const groupedByFolder = useMemo(() => {
    const groups = new Map<string, ProjectSourceFile[]>();
    for (const file of filteredFiles) {
      const list = groups.get(file.folder) ?? [];
      list.push(file);
      groups.set(file.folder, list);
    }
    return Array.from(groups.entries());
  }, [filteredFiles]);

  const activeFile =
    XCODE_PROJECT_FILES.find((f) => f.path === selectedPath) ??
    filteredFiles[0] ??
    XCODE_PROJECT_FILES[0];

  const handleCopy = () => {
    if (!activeFile) return;
    navigator.clipboard?.writeText(activeFile.content).catch(() => {});
    setCopied(true);
    window.setTimeout(() => setCopied(false), 1800);
  };

  const handleDownloadSingle = () => {
    if (!activeFile) return;
    const blob = new Blob([activeFile.content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = activeFile.name;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  };

  const swiftCount = XCODE_PROJECT_FILES.filter((f) => f.language === 'swift').length;

  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#202927] dark:text-[#F2F5F4]">
            Native iOS Xcode Project Source
          </h1>
          <p className="mt-1 text-sm text-[#5C6B67] dark:text-[#9EABA7]">
            {XCODE_PROJECT_FILES.length} generated repository files · {swiftCount} Swift files · SwiftUI + SwiftData + XCTest + Daily.xcodeproj
          </p>
        </div>

        <div className="relative w-full sm:w-72">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[#5C6B67]" />
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Filter files or Swift symbols..."
            aria-label="Filter Xcode source files"
            className="min-h-[40px] w-full rounded-xl border border-[#E3E7E5] bg-white pl-9 pr-3 text-sm text-[#202927] outline-none focus:border-[#167854] dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
          />
        </div>
      </div>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12 lg:items-stretch">
        {/* File Tree */}
        <aside className="max-h-[680px] overflow-y-auto rounded-2xl border border-[#E3E7E5] bg-white p-3 dark:border-[#2E3331] dark:bg-[#1C1E1D] lg:col-span-4">
          {groupedByFolder.length === 0 ? (
            <p className="p-4 text-sm text-[#5C6B67] dark:text-[#9EABA7]">
              No matching Swift or project files.
            </p>
          ) : (
            <div className="flex flex-col gap-3">
              {groupedByFolder.map(([folder, files]) => (
                <div key={folder}>
                  <div className="flex items-center gap-1.5 px-2 py-1 text-xs font-semibold text-[#5C6B67] dark:text-[#9EABA7]">
                    <Folder className="h-3.5 w-3.5 shrink-0" />
                    <span className="truncate">{folder}</span>
                  </div>
                  <div className="mt-0.5 flex flex-col gap-0.5">
                    {files.map((file) => {
                      const selected = activeFile?.path === file.path;
                      return (
                        <button
                          key={file.path}
                          type="button"
                          onClick={() => onSelectPath(file.path)}
                          className={`flex min-h-[36px] w-full items-center gap-2 rounded-lg px-2.5 py-1.5 text-left text-xs transition-colors ${
                            selected
                              ? 'bg-[#E7F3EE] font-semibold text-[#167854] dark:bg-[#16382B] dark:text-[#22A06B]'
                              : 'text-[#202927] hover:bg-[#F6F7F6] dark:text-[#F2F5F4] dark:hover:bg-[#252827]'
                          }`}
                        >
                          <FileCode2 className="h-3.5 w-3.5 shrink-0 opacity-75" />
                          <span className="truncate font-mono">{file.name}</span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
          )}
        </aside>

        {/* Source Code Viewer */}
        <div className="flex max-h-[680px] flex-col overflow-hidden rounded-2xl border border-[#E3E7E5] bg-white dark:border-[#2E3331] dark:bg-[#1C1E1D] lg:col-span-8">
          {activeFile && (
            <>
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E3E7E5] px-4 py-3 dark:border-[#2E3331]">
                <div className="min-w-0">
                  <p className="truncate font-mono text-xs font-semibold text-[#202927] dark:text-[#F2F5F4]">
                    {activeFile.path}
                  </p>
                  <p className="text-[11px] tabular-nums text-[#5C6B67] dark:text-[#9EABA7]">
                    {activeFile.content.split('\n').length} lines · {activeFile.language}
                  </p>
                </div>
                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    onClick={handleCopy}
                    className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-[#E3E7E5] px-3 py-1.5 text-xs font-medium text-[#202927] hover:bg-[#F6F7F6] dark:border-[#2E3331] dark:text-[#F2F5F4] dark:hover:bg-[#252827]"
                  >
                    {copied ? <Check className="h-3.5 w-3.5 text-[#167854]" /> : <Copy className="h-3.5 w-3.5" />}
                    <span>{copied ? 'Copied' : 'Copy'}</span>
                  </button>
                  <button
                    type="button"
                    onClick={handleDownloadSingle}
                    className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-[#E3E7E5] px-3 py-1.5 text-xs font-medium text-[#202927] hover:bg-[#F6F7F6] dark:border-[#2E3331] dark:text-[#F2F5F4] dark:hover:bg-[#252827]"
                  >
                    <Download className="h-3.5 w-3.5" />
                    <span>Download</span>
                  </button>
                </div>
              </div>

              <div className="flex-1 overflow-auto bg-[#FBFBFB] p-4 dark:bg-[#141615]">
                <pre className="font-mono text-xs leading-relaxed text-[#202927] dark:text-[#E5ECE9]">
                  <code>{activeFile.content}</code>
                </pre>
              </div>
            </>
          )}
        </div>
      </div>
    </div>
  );
}
