import React, { useEffect, useRef, useState } from 'react';
import {
  Camera,
  Check,
  Image as ImageIcon,
  Loader2,
  Plus,
  RotateCcw,
  Trash2,
  X,
  ZoomIn,
  ZoomOut,
} from 'lucide-react';
import {
  NOTE_MAX_PHOTOS_PER_DAY,
  type AppLanguage,
  type NotePhotoDTO,
  type PhotoPayloadInput,
} from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';

const MAX_FULL_EDGE = 1600;
const FULL_JPEG_QUALITY = 0.82;
const MAX_THUMB_EDGE = 320;
const THUMB_JPEG_QUALITY = 0.72;

function estimateBase64Bytes(dataUrl: string): number {
  const commaIdx = dataUrl.indexOf(',');
  if (commaIdx === -1) return dataUrl.length;
  const base64Len = dataUrl.length - commaIdx - 1;
  return Math.max(1, Math.round((base64Len * 3) / 4));
}

export function formatByteSize(bytes: number): string {
  if (bytes >= 1024 * 1024) {
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }
  return `${Math.max(1, Math.round(bytes / 1024))} KB`;
}

/**
 * Re-encodes any user-picked image on-device via HTML canvas into compressed JPEG
 * plus a 320px thumbnail, stripping EXIF/GPS metadata (mirrors OnDevicePhotoProcessor.swift).
 */
export async function compressImageFileToJpegPayload(file: File): Promise<PhotoPayloadInput> {
  const objectUrl = URL.createObjectURL(file);
  try {
    const img = await new Promise<HTMLImageElement>((resolve, reject) => {
      const el = new Image();
      el.onload = () => resolve(el);
      el.onerror = () => reject(new Error('Image decode failed'));
      el.src = objectUrl;
    });

    const srcW = Math.max(1, img.naturalWidth || img.width);
    const srcH = Math.max(1, img.naturalHeight || img.height);
    const fullScale = Math.min(1, MAX_FULL_EDGE / Math.max(srcW, srcH));
    const fullW = Math.max(1, Math.round(srcW * fullScale));
    const fullH = Math.max(1, Math.round(srcH * fullScale));

    const fullCanvas = document.createElement('canvas');
    fullCanvas.width = fullW;
    fullCanvas.height = fullH;
    const fullCtx = fullCanvas.getContext('2d');
    if (!fullCtx) throw new Error('Canvas unavailable');
    fullCtx.drawImage(img, 0, 0, fullW, fullH);
    const imageDataUrl = fullCanvas.toDataURL('image/jpeg', FULL_JPEG_QUALITY);

    const thumbScale = Math.min(1, MAX_THUMB_EDGE / Math.max(fullW, fullH));
    const thumbW = Math.max(1, Math.round(fullW * thumbScale));
    const thumbH = Math.max(1, Math.round(fullH * thumbScale));
    const thumbCanvas = document.createElement('canvas');
    thumbCanvas.width = thumbW;
    thumbCanvas.height = thumbH;
    const thumbCtx = thumbCanvas.getContext('2d');
    if (!thumbCtx) throw new Error('Thumbnail canvas unavailable');
    thumbCtx.drawImage(fullCanvas, 0, 0, thumbW, thumbH);
    const thumbnailDataUrl = thumbCanvas.toDataURL('image/jpeg', THUMB_JPEG_QUALITY);

    return {
      imageDataUrl,
      thumbnailDataUrl,
      pixelWidth: fullW,
      pixelHeight: fullH,
      byteSize: estimateBase64Bytes(imageDataUrl),
    };
  } finally {
    URL.revokeObjectURL(objectUrl);
  }
}

/** Draws a quiet, realistic journal photograph on an HTML canvas for offline simulator camera capture. */
function drawJournalScene(
  ctx: CanvasRenderingContext2D,
  width: number,
  height: number,
  sceneIndex: number,
  dateLabel: string
) {
  const mode = ((sceneIndex % 4) + 4) % 4;

  if (mode === 0) {
    // Morning Desk & Sunbeams
    const bg = ctx.createLinearGradient(0, 0, width, height);
    bg.addColorStop(0, '#F5EFE4');
    bg.addColorStop(0.55, '#E7D8C0');
    bg.addColorStop(1, '#CBB392');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, width, height);

    // Soft window sunbeams
    ctx.save();
    ctx.fillStyle = 'rgba(255, 250, 236, 0.42)';
    ctx.beginPath();
    ctx.moveTo(width * 0.08, 0);
    ctx.lineTo(width * 0.48, 0);
    ctx.lineTo(width * 0.78, height);
    ctx.lineTo(width * 0.3, height);
    ctx.closePath();
    ctx.fill();
    ctx.restore();

    // Open minimalist notebook
    ctx.fillStyle = '#FCFBF7';
    ctx.shadowColor = 'rgba(62, 46, 28, 0.14)';
    ctx.shadowBlur = 24;
    ctx.shadowOffsetY = 12;
    ctx.beginPath();
    ctx.roundRect(width * 0.09, height * 0.24, width * 0.5, height * 0.58, 16);
    ctx.fill();
    ctx.shadowColor = 'transparent';

    // Subtle ruled lines on notebook
    ctx.strokeStyle = 'rgba(130, 120, 108, 0.18)';
    ctx.lineWidth = 2;
    for (let i = 0; i < 6; i += 1) {
      const y = height * 0.36 + i * (height * 0.068);
      ctx.beginPath();
      ctx.moveTo(width * 0.15, y);
      ctx.lineTo(width * 0.52, y);
      ctx.stroke();
    }

    // Ceramic coffee cup
    const cx = width * 0.74;
    const cy = height * 0.54;
    ctx.fillStyle = 'rgba(54, 40, 26, 0.15)';
    ctx.beginPath();
    ctx.ellipse(cx + 10, cy + 16, width * 0.145, width * 0.145, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = '#F7F4EE';
    ctx.beginPath();
    ctx.arc(cx, cy, width * 0.14, 0, Math.PI * 2);
    ctx.fill();

    const coffee = ctx.createRadialGradient(cx - 14, cy - 14, 8, cx, cy, width * 0.11);
    coffee.addColorStop(0, '#9E683B');
    coffee.addColorStop(0.7, '#6D4223');
    coffee.addColorStop(1, '#4E2D16');
    ctx.fillStyle = coffee;
    ctx.beginPath();
    ctx.arc(cx, cy, width * 0.11, 0, Math.PI * 2);
    ctx.fill();

    // Latte foam crescent
    ctx.fillStyle = 'rgba(246, 232, 212, 0.72)';
    ctx.beginPath();
    ctx.ellipse(cx - 10, cy - 8, width * 0.048, width * 0.025, -0.45, 0, Math.PI * 2);
    ctx.fill();
  } else if (mode === 1) {
    // Golden Evening Walk
    const sky = ctx.createLinearGradient(0, 0, 0, height);
    sky.addColorStop(0, '#2F4D47');
    sky.addColorStop(0.45, '#8A9A7E');
    sky.addColorStop(0.72, '#E8B87D');
    sky.addColorStop(1, '#D18D56');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, width, height);

    // Warm sun glow
    const sun = ctx.createRadialGradient(width * 0.66, height * 0.54, 10, width * 0.66, height * 0.54, width * 0.28);
    sun.addColorStop(0, 'rgba(255, 246, 219, 0.95)');
    sun.addColorStop(0.35, 'rgba(255, 214, 148, 0.52)');
    sun.addColorStop(1, 'rgba(255, 214, 148, 0)');
    ctx.fillStyle = sun;
    ctx.fillRect(0, 0, width, height);

    // Distant ridge
    ctx.fillStyle = '#36554C';
    ctx.beginPath();
    ctx.moveTo(0, height * 0.7);
    ctx.quadraticCurveTo(width * 0.3, height * 0.55, width * 0.58, height * 0.66);
    ctx.quadraticCurveTo(width * 0.82, height * 0.74, width, height * 0.62);
    ctx.lineTo(width, height);
    ctx.lineTo(0, height);
    ctx.closePath();
    ctx.fill();

    // Foreground meadow silhouette
    ctx.fillStyle = '#1E362F';
    ctx.beginPath();
    ctx.moveTo(0, height * 0.78);
    ctx.quadraticCurveTo(width * 0.42, height * 0.68, width, height * 0.82);
    ctx.lineTo(width, height);
    ctx.lineTo(0, height);
    ctx.closePath();
    ctx.fill();
  } else if (mode === 2) {
    // Quiet Reading Corner
    const bg = ctx.createLinearGradient(0, 0, width, height);
    bg.addColorStop(0, '#E3EAE6');
    bg.addColorStop(1, '#C5D3CB');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, width, height);

    // Warm lamp arc
    const lamp = ctx.createRadialGradient(width * 0.25, height * 0.2, 20, width * 0.25, height * 0.2, width * 0.65);
    lamp.addColorStop(0, 'rgba(255, 239, 198, 0.75)');
    lamp.addColorStop(1, 'rgba(255, 239, 198, 0)');
    ctx.fillStyle = lamp;
    ctx.fillRect(0, 0, width, height);

    // Open book pages
    ctx.fillStyle = '#FAF8F2';
    ctx.shadowColor = 'rgba(22, 46, 36, 0.14)';
    ctx.shadowBlur = 22;
    ctx.shadowOffsetY = 10;
    ctx.beginPath();
    ctx.roundRect(width * 0.14, height * 0.26, width * 0.72, height * 0.52, 14);
    ctx.fill();
    ctx.shadowColor = 'transparent';

    // Book spine crease
    const spine = ctx.createLinearGradient(width * 0.47, 0, width * 0.53, 0);
    spine.addColorStop(0, 'rgba(30, 42, 38, 0)');
    spine.addColorStop(0.5, 'rgba(30, 42, 38, 0.12)');
    spine.addColorStop(1, 'rgba(30, 42, 38, 0)');
    ctx.fillStyle = spine;
    ctx.fillRect(width * 0.47, height * 0.26, width * 0.06, height * 0.52);

    // Sage bookmark ribbon
    ctx.fillStyle = '#167854';
    ctx.beginPath();
    ctx.moveTo(width * 0.495, height * 0.26);
    ctx.lineTo(width * 0.52, height * 0.26);
    ctx.lineTo(width * 0.52, height * 0.84);
    ctx.lineTo(width * 0.507, height * 0.8);
    ctx.lineTo(width * 0.495, height * 0.84);
    ctx.closePath();
    ctx.fill();
  } else {
    // Rainy Window & Green Tea
    const bg = ctx.createLinearGradient(0, 0, width, height);
    bg.addColorStop(0, '#1C352E');
    bg.addColorStop(0.6, '#2A4E43');
    bg.addColorStop(1, '#162823');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, width, height);

    // Soft glass bokeh highlights
    const bokehSpots = [
      [0.2, 0.28, 0.11, 'rgba(182, 232, 206, 0.16)'],
      [0.76, 0.24, 0.14, 'rgba(255, 224, 172, 0.14)'],
      [0.52, 0.44, 0.09, 'rgba(255, 255, 255, 0.12)'],
      [0.84, 0.66, 0.1, 'rgba(144, 214, 179, 0.15)'],
      [0.28, 0.72, 0.12, 'rgba(255, 234, 186, 0.12)'],
    ] as const;

    for (const [bx, by, br, color] of bokehSpots) {
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.arc(width * bx, height * by, width * br, 0, Math.PI * 2);
      ctx.fill();
    }

    // Subtle rain streaks
    ctx.strokeStyle = 'rgba(230, 245, 238, 0.22)';
    ctx.lineWidth = 2;
    for (let i = 0; i < 18; i += 1) {
      const rx = ((i * 73 + 29) % 92) / 100 * width;
      const ry = ((i * 47 + 17) % 80) / 100 * height;
      ctx.beginPath();
      ctx.moveTo(rx, ry);
      ctx.lineTo(rx - 6, ry + 26);
      ctx.stroke();
    }
  }

  // Quiet bottom-right film date stamp
  ctx.fillStyle = 'rgba(0, 0, 0, 0.32)';
  ctx.beginPath();
  ctx.roundRect(width - 178, height - 46, 154, 28, 8);
  ctx.fill();
  ctx.fillStyle = 'rgba(255, 255, 255, 0.92)';
  ctx.font = '600 15px -apple-system, BlinkMacSystemFont, sans-serif';
  ctx.textAlign = 'right';
  ctx.fillText(dateLabel, width - 36, height - 27);
  ctx.textAlign = 'left';
}

export function captureCanvasSceneToJpegPayload(
  sceneIndex: number,
  dateLabel: string
): PhotoPayloadInput {
  const fullW = 800;
  const fullH = 600;
  const fullCanvas = document.createElement('canvas');
  fullCanvas.width = fullW;
  fullCanvas.height = fullH;
  const fullCtx = fullCanvas.getContext('2d');
  if (fullCtx) {
    drawJournalScene(fullCtx, fullW, fullH, sceneIndex, dateLabel);
  }
  const imageDataUrl = fullCanvas.toDataURL('image/jpeg', FULL_JPEG_QUALITY);

  const thumbW = 320;
  const thumbH = 240;
  const thumbCanvas = document.createElement('canvas');
  thumbCanvas.width = thumbW;
  thumbCanvas.height = thumbH;
  const thumbCtx = thumbCanvas.getContext('2d');
  if (thumbCtx) {
    thumbCtx.drawImage(fullCanvas, 0, 0, thumbW, thumbH);
  }
  const thumbnailDataUrl = thumbCanvas.toDataURL('image/jpeg', THUMB_JPEG_QUALITY);

  return {
    imageDataUrl,
    thumbnailDataUrl,
    pixelWidth: fullW,
    pixelHeight: fullH,
    byteSize: estimateBase64Bytes(imageDataUrl),
  };
}

// MARK: - Photo Attachment Strip (Editable in Note Editor, Read-Only in Daily Detail)

interface PhotoAttachmentStripProps {
  photos: NotePhotoDTO[];
  isEditable: boolean;
  isImporting?: boolean;
  errorMessage?: string | null;
  lang: AppLanguage;
  isPhoneDark: boolean;
  onRequestCamera?: () => void;
  onImportFiles?: (files: FileList) => void;
  onSelectPhoto: (photo: NotePhotoDTO) => void;
  onDeletePhoto?: (photoId: string) => void;
}

export function PhotoAttachmentStrip({
  photos,
  isEditable,
  isImporting = false,
  errorMessage = null,
  lang,
  isPhoneDark,
  onRequestCamera,
  onImportFiles,
  onSelectPhoto,
  onDeletePhoto,
}: PhotoAttachmentStripProps) {
  const t = STRINGS[lang];
  const [menuOpen, setMenuOpen] = useState(false);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const remainingSlots = Math.max(0, NOTE_MAX_PHOTOS_PER_DAY - photos.length);
  const canAddMore = isEditable && remainingSlots > 0;

  if (!isEditable && photos.length === 0) {
    return null;
  }

  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const destructiveText = isPhoneDark ? 'text-[#E56B6B]' : 'text-[#A63636]';

  const headerLabel =
    photos.length === 0
      ? t.photosOptional
      : t.photosCount
          .replace('{n}', String(photos.length))
          .replace('{max}', String(NOTE_MAX_PHOTOS_PER_DAY));

  return (
    <div data-testid="photo-attachment-strip" className={`rounded-[16px] p-3.5 ${cardSurface}`}>
      <div className="flex items-center justify-between gap-2">
        <div className={`inline-flex items-center gap-1.5 text-[11px] font-medium ${mutedText}`}>
          <ImageIcon className="h-3.5 w-3.5 shrink-0" />
          <span>{headerLabel}</span>
        </div>

        {canAddMore && (
          <div className="relative">
            <button
              type="button"
              aria-expanded={menuOpen}
              disabled={isImporting}
              onClick={() => setMenuOpen((prev) => !prev)}
              className={`inline-flex min-h-[34px] items-center gap-1 rounded-lg px-2 text-xs font-semibold transition-colors hover:bg-black/5 disabled:opacity-50 dark:hover:bg-white/5 ${primaryText}`}
            >
              <Plus className="h-3.5 w-3.5" />
              <span>{t.photosAdd}</span>
            </button>

            {menuOpen && (
              <div
                role="menu"
                className={`absolute right-0 top-9 z-20 w-44 overflow-hidden rounded-xl border shadow-lg ${
                  isPhoneDark
                    ? 'border-[#2E3331] bg-[#252827] text-[#F2F5F4]'
                    : 'border-[#E3E7E5] bg-white text-[#202927]'
                }`}
              >
                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setMenuOpen(false);
                    onRequestCamera?.();
                  }}
                  className="flex min-h-[42px] w-full items-center gap-2.5 px-3.5 text-left text-xs font-medium transition-colors hover:bg-black/5 dark:hover:bg-white/5"
                >
                  <Camera className={`h-4 w-4 shrink-0 ${primaryText}`} />
                  <span>{t.photosTakePhoto}</span>
                </button>
                <div className="h-px bg-black/8 dark:bg-white/10" />
                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setMenuOpen(false);
                    fileInputRef.current?.click();
                  }}
                  className="flex min-h-[42px] w-full items-center gap-2.5 px-3.5 text-left text-xs font-medium transition-colors hover:bg-black/5 dark:hover:bg-white/5"
                >
                  <ImageIcon className={`h-4 w-4 shrink-0 ${primaryText}`} />
                  <span>{t.photosChooseLibrary}</span>
                </button>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Hidden native library file input */}
      {isEditable && (
        <input
          ref={fileInputRef}
          type="file"
          accept="image/*"
          multiple
          aria-label={t.photosChooseLibrary}
          className="hidden"
          onChange={(e) => {
            if (e.target.files && e.target.files.length > 0) {
              onImportFiles?.(e.target.files);
            }
            e.target.value = '';
          }}
        />
      )}

      {isImporting && (
        <div className={`mt-2.5 flex items-center gap-2 text-xs ${mutedText}`}>
          <Loader2 className="h-3.5 w-3.5 animate-spin" />
          <span>{t.photosImporting}</span>
        </div>
      )}

      {photos.length > 0 && (
        <div className="mt-1 flex items-center gap-2.5 overflow-x-auto pb-1 pr-2 pt-2">
          {photos.map((photo, index) => (
            <div key={photo.id} className="relative h-[74px] w-[74px] shrink-0">
              <button
                type="button"
                aria-label={`${t.photosOpen} ${index + 1}`}
                onClick={() => onSelectPhoto(photo)}
                className="block h-full w-full overflow-hidden rounded-[12px] ring-1 ring-black/10 transition-transform active:scale-95 dark:ring-white/15"
              >
                <img
                  src={photo.thumbnailDataUrl}
                  alt={`${t.photosOpen} ${index + 1}`}
                  className="h-full w-full object-cover"
                />
              </button>

              {isEditable && onDeletePhoto && (
                <button
                  type="button"
                  aria-label={`${t.photosRemove} ${index + 1}`}
                  onClick={() => onDeletePhoto(photo.id)}
                  className="absolute -right-1 -top-1 flex h-6 w-6 items-center justify-center rounded-full bg-black/80 text-white shadow-sm ring-1 ring-white/30 transition-transform hover:scale-105"
                >
                  <X className="h-3 w-3" />
                </button>
              )}
            </div>
          ))}

          {canAddMore && (
            <button
              type="button"
              aria-label={t.photosAdd}
              disabled={isImporting}
              onClick={() => setMenuOpen((prev) => !prev)}
              className={`flex h-[74px] w-[74px] shrink-0 flex-col items-center justify-center gap-1 rounded-[12px] border border-dashed text-[11px] font-medium transition-colors ${
                isPhoneDark
                  ? 'border-[#38403D] bg-[#252827]/70 text-[#9EABA7] hover:border-[#22A06B]'
                  : 'border-[#CBD4D0] bg-[#F6F7F6] text-[#5C6B67] hover:border-[#167854]'
              }`}
            >
              <Plus className="h-4 w-4" />
              <span className="tabular-nums">
                {photos.length}/{NOTE_MAX_PHOTOS_PER_DAY}
              </span>
            </button>
          )}
        </div>
      )}

      {photos.length > 0 && isEditable && (
        <p className={`mt-2 text-[10px] ${mutedText}`}>{t.photosStorageNote}</p>
      )}

      {errorMessage && (
        <p role="alert" className={`mt-2 text-xs font-medium ${destructiveText}`}>
          {errorMessage}
        </p>
      )}
    </div>
  );
}

// MARK: - Compact Today Thumbnail Preview (Mirrors TodayView.swift)

export function TodayPhotoThumbnails({
  photos,
  lang,
  isPhoneDark,
}: {
  photos: NotePhotoDTO[];
  lang: AppLanguage;
  isPhoneDark: boolean;
}) {
  if (photos.length === 0) return null;
  const t = STRINGS[lang];
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';

  return (
    <div className="mt-2.5 flex items-center gap-1.5">
      {photos.slice(0, 4).map((photo, index) => (
        <div
          key={photo.id}
          className="h-12 w-12 shrink-0 overflow-hidden rounded-[9px] ring-1 ring-black/10 dark:ring-white/15"
        >
          <img
            src={photo.thumbnailDataUrl}
            alt={`${t.photosOpen} ${index + 1}`}
            className="h-full w-full object-cover"
          />
        </div>
      ))}
      <span className={`ml-1 inline-flex items-center gap-1 text-[11px] font-medium tabular-nums ${mutedText}`}>
        <ImageIcon className="h-3 w-3" />
        {t.photosCountSimple.replace('{n}', String(photos.length))}
      </span>
    </div>
  );
}

// MARK: - On-Device Camera Capture Sheet (Mirrors CameraCaptureView.swift)

interface SimulatorCameraModalProps {
  open: boolean;
  dateLabel: string;
  lang: AppLanguage;
  initialSceneIndex: number;
  onCapture: (payload: PhotoPayloadInput) => void;
  onImportFile: (file: File) => void;
  onClose: () => void;
}

export function SimulatorCameraModal({
  open,
  dateLabel,
  lang,
  initialSceneIndex,
  onCapture,
  onImportFile,
  onClose,
}: SimulatorCameraModalProps) {
  const t = STRINGS[lang];
  const previewCanvasRef = useRef<HTMLCanvasElement | null>(null);
  const directCameraFileRef = useRef<HTMLInputElement | null>(null);
  const [sceneIndex, setSceneIndex] = useState(initialSceneIndex % 4);
  const [capturedPayload, setCapturedPayload] = useState<PhotoPayloadInput | null>(null);

  useEffect(() => {
    if (open) {
      setSceneIndex(initialSceneIndex % 4);
      setCapturedPayload(null);
    }
  }, [open, initialSceneIndex]);

  useEffect(() => {
    if (!open || capturedPayload) return;
    const canvas = previewCanvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    drawJournalScene(ctx, canvas.width, canvas.height, sceneIndex, dateLabel);
  }, [open, sceneIndex, dateLabel, capturedPayload]);

  if (!open) return null;

  const sceneLabels = [
    t.cameraSceneMorning,
    t.cameraSceneWalk,
    t.cameraSceneReading,
    t.cameraSceneRain,
  ];

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={t.cameraTitle}
      className="absolute inset-0 z-40 flex flex-col bg-[#0A0C0B] pt-11 text-white"
    >
      {/* Camera Top Bar */}
      <div className="flex items-center justify-between px-4 pb-2 pt-1">
        <button
          type="button"
          onClick={onClose}
          className="min-h-[40px] px-1 text-sm font-medium text-white/85 hover:text-white"
        >
          {t.cancel}
        </button>
        <span className="text-xs font-semibold tracking-wide text-white/85 uppercase">
          {t.cameraTitle}
        </span>
        <button
          type="button"
          onClick={() => directCameraFileRef.current?.click()}
          className="min-h-[40px] px-1 text-xs font-medium text-[#4AD395] hover:opacity-90"
        >
          {t.cameraUploadFile}
        </button>
        <input
          ref={directCameraFileRef}
          type="file"
          accept="image/*"
          capture="environment"
          aria-label={t.cameraUploadFile}
          className="hidden"
          onChange={(e) => {
            const file = e.target.files?.[0];
            if (file) {
              onImportFile(file);
              onClose();
            }
            e.target.value = '';
          }}
        />
      </div>

      {/* True 4:3 iOS Camera Viewfinder */}
      <div className="flex flex-1 items-center justify-center px-4">
        <div className="relative aspect-[4/3] w-full overflow-hidden rounded-[20px] bg-black ring-1 ring-white/15">
          {capturedPayload ? (
            <img
              src={capturedPayload.imageDataUrl}
              alt={t.cameraTitle}
              className="h-full w-full object-cover"
            />
          ) : (
            <>
              <canvas
                ref={previewCanvasRef}
                width={640}
                height={480}
                className="h-full w-full object-cover"
              />
              {/* Rule-of-thirds viewfinder guides */}
              <div className="pointer-events-none absolute inset-0 grid grid-cols-3 grid-rows-3 opacity-25">
                <div className="border-b border-r border-white/60" />
                <div className="border-b border-r border-white/60" />
                <div className="border-b border-white/60" />
                <div className="border-b border-r border-white/60" />
                <div className="border-b border-r border-white/60" />
                <div className="border-b border-white/60" />
                <div className="border-r border-white/60" />
                <div className="border-r border-white/60" />
                <div />
              </div>
            </>
          )}
        </div>
      </div>

      {/* Scene Selector & Shutter Controls */}
      <div className="px-5 pb-7 pt-4">
        {!capturedPayload ? (
          <>
            <div className="mb-4 flex items-center justify-center gap-1.5 overflow-x-auto">
              {sceneLabels.map((label, idx) => (
                <button
                  key={label}
                  type="button"
                  onClick={() => setSceneIndex(idx)}
                  className={`rounded-full px-2.5 py-1 text-[11px] font-medium transition-colors ${
                    sceneIndex === idx
                      ? 'bg-[#22A06B] text-white'
                      : 'bg-white/10 text-white/75 hover:bg-white/15'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>

            <div className="flex items-center justify-center">
              <button
                type="button"
                aria-label={t.cameraShutter}
                onClick={() => {
                  const payload = captureCanvasSceneToJpegPayload(sceneIndex, dateLabel);
                  setCapturedPayload(payload);
                }}
                className="flex h-[68px] w-[68px] items-center justify-center rounded-full border-4 border-white p-1 transition-transform active:scale-95"
              >
                <span className="h-full w-full rounded-full bg-white" />
              </button>
            </div>
          </>
        ) : (
          <div className="flex items-center justify-between gap-3">
            <button
              type="button"
              onClick={() => setCapturedPayload(null)}
              className="inline-flex min-h-[46px] flex-1 items-center justify-center gap-1.5 rounded-[14px] bg-white/15 text-sm font-semibold text-white transition-opacity hover:opacity-90"
            >
              <RotateCcw className="h-4 w-4" />
              <span>{t.cameraRetake}</span>
            </button>
            <button
              type="button"
              onClick={() => {
                onCapture(capturedPayload);
                onClose();
              }}
              className="inline-flex min-h-[46px] flex-1 items-center justify-center gap-1.5 rounded-[14px] bg-[#22A06B] text-sm font-semibold text-white transition-opacity hover:opacity-90"
            >
              <Check className="h-4 w-4" />
              <span>{t.cameraUsePhoto}</span>
            </button>
          </div>
        )}
      </div>
    </div>
  );
}

// MARK: - Full-Screen Photo Lightbox (Mirrors PhotoLightboxView.swift)

interface PhotoLightboxModalProps {
  photo: NotePhotoDTO | null;
  lang: AppLanguage;
  onClose: () => void;
  onDelete?: (photoId: string) => void;
}

export function PhotoLightboxModal({
  photo,
  lang,
  onClose,
  onDelete,
}: PhotoLightboxModalProps) {
  const [zoomed, setZoomed] = useState(false);

  useEffect(() => {
    setZoomed(false);
  }, [photo?.id]);

  if (!photo) return null;
  const t = STRINGS[lang];

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={t.photosOpen}
      className="absolute inset-0 z-40 flex flex-col bg-black pt-11 text-white"
    >
      <div className="flex items-center justify-between px-4 pb-2 pt-1">
        <button
          type="button"
          onClick={onClose}
          className="min-h-[40px] px-1 text-sm font-semibold text-white"
        >
          {t.done}
        </button>
        <span className="text-[11px] font-medium text-white/70 tabular-nums">
          JPEG · {formatByteSize(photo.byteSize)} · {photo.pixelWidth}×{photo.pixelHeight}
        </span>
        <div className="flex items-center gap-1">
          <button
            type="button"
            aria-label={zoomed ? 'Zoom out' : 'Zoom in'}
            onClick={() => setZoomed((z) => !z)}
            className="flex h-10 w-10 items-center justify-center rounded-full text-white/85 hover:bg-white/10"
          >
            {zoomed ? <ZoomOut className="h-4 w-4" /> : <ZoomIn className="h-4 w-4" />}
          </button>
          {onDelete && (
            <button
              type="button"
              aria-label={t.delete}
              onClick={() => {
                onDelete(photo.id);
                onClose();
              }}
              className="flex h-10 w-10 items-center justify-center rounded-full text-[#E56B6B] hover:bg-white/10"
            >
              <Trash2 className="h-4 w-4" />
            </button>
          )}
        </div>
      </div>

      <div className="flex flex-1 items-center justify-center overflow-hidden p-4">
        <img
          src={photo.imageDataUrl}
          alt={t.photosOpen}
          onClick={() => setZoomed((z) => !z)}
          className={`max-h-full max-w-full cursor-pointer rounded-xl object-contain transition-transform duration-200 ${
            zoomed ? 'scale-150' : 'scale-100'
          }`}
        />
      </div>
    </div>
  );
}
