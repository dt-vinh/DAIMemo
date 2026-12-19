export interface ProjectSourceFile {
  path: string;
  name: string;
  folder: string;
  language: 'swift' | 'strings' | 'plist' | 'json' | 'yaml' | 'pbxproj' | 'markdown';
  content: string;
}

const rawSwiftAndResources = import.meta.glob<string>(
  [
    '/Daily/**/*.swift',
    '/Daily/**/*.strings',
    '/Daily/**/*.plist',
    '/Daily/**/*.entitlements',
    '/Daily/**/*.json',
    '/DailyWidgets/**/*.swift',
    '/DailyWidgets/**/*.plist',
    '/DailyWidgets/**/*.entitlements',
    '/Daily.xcodeproj/project.pbxproj',
    '/Daily.xcodeproj/xcshareddata/xcschemes/Daily.xcscheme',
    '/project.yml',
    '/README.md',
    '/BUILD_GUIDE.md',
    '/REQUIREMENTS_TRACEABILITY.md',
    '/TEST_REPORT.md',
  ],
  { query: '?raw', import: 'default', eager: true }
);

function detectLanguage(path: string): ProjectSourceFile['language'] {
  if (path.endsWith('.swift')) return 'swift';
  if (path.endsWith('.strings')) return 'strings';
  if (path.endsWith('.plist') || path.endsWith('.xcscheme') || path.endsWith('.entitlements')) return 'plist';
  if (path.endsWith('.json')) return 'json';
  if (path.endsWith('.yml')) return 'yaml';
  if (path.endsWith('.pbxproj')) return 'pbxproj';
  return 'markdown';
}

export const XCODE_PROJECT_FILES: ProjectSourceFile[] = Object.entries(rawSwiftAndResources)
  .map(([rawPath, content]) => {
    const cleanPath = rawPath.startsWith('/') ? rawPath.slice(1) : rawPath;
    const segments = cleanPath.split('/');
    const name = segments[segments.length - 1];
    const folder = segments.length > 1 ? segments.slice(0, -1).join('/') : 'Root';
    return {
      path: cleanPath,
      name,
      folder,
      language: detectLanguage(cleanPath),
      content: typeof content === 'string' ? content : String(content),
    };
  })
  .sort((a, b) => a.path.localeCompare(b.path));

export function downloadAllSwiftBundle(): void {
  const payload = {
    project: 'Daily — Check-in & Notes (Native iOS V1.1)',
    exportedAt: new Date().toISOString(),
    fileCount: XCODE_PROJECT_FILES.length,
    files: XCODE_PROJECT_FILES.map((f) => ({
      path: f.path,
      content: f.content,
    })),
  };
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'Daily-iOS-V1.1-Xcode-Source.json';
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}
