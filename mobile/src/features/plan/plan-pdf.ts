import { Platform } from 'react-native';
import { getPlanPdf, type PlanCalendar, type PlanPeriod, type PlanRange } from '@/api/plans';
import { downloadUrl, shareFile } from '@/features/privacy/share-export';
import { t } from '@/i18n';

type DatedPlan = PlanCalendar & { starts_on?: string };

const PERIOD_ORDER: Record<PlanPeriod, number> = { current: 0, upcoming: 1, finished: 2 };

/**
 * Week to print: the one Hoy shows, so a plan in its week wins over one still
 * to come or past; on a tie the first plan given (the training one). Null when
 * no plan has calendar dates: the API then uses the current week.
 */
export function pdfRange(plans: (DatedPlan | null)[]): PlanRange | null {
  const [plan] = plans
    .filter((item): item is DatedPlan => Boolean(item?.starts_on && item.ends_on))
    .sort((a, b) => PERIOD_ORDER[a.period ?? 'current'] - PERIOD_ORDER[b.period ?? 'current']);

  return plan ? { from: plan.starts_on!, to: plan.ends_on! } : null;
}

const filenameFor = (range: PlanRange | null) => `nutriforma-plan${range ? `-${range.from}` : ''}.pdf`;

// Object URL of the last PDF. It lives until the next one (or until the page
// goes away): the viewer reads it again when the user reloads the tab or saves
// the file, so it cannot be revoked as soon as the tab loads.
let lastUrl: string | null = null;

function objectUrl(content: ArrayBuffer): string {
  if (lastUrl) URL.revokeObjectURL(lastUrl);
  lastUrl = URL.createObjectURL(new Blob([content], { type: 'application/pdf' }));

  return lastUrl;
}

function showInTab(tab: Window, title: string, message: string): void {
  tab.document.title = title;
  tab.document.body.textContent = message;
}

async function openOnWeb(range: PlanRange | null): Promise<void> {
  // Before any await: popup blockers only allow a tab opened within the tap.
  const tab = window.open('', '_blank');
  if (tab) showInTab(tab, t('pdf.preparing'), t('pdf.preparing'));

  try {
    const url = objectUrl(await getPlanPdf(range));
    if (!tab) downloadUrl(url, filenameFor(range));
    // A tab closed while it loaded means the user changed their mind.
    else if (!tab.closed) {
      // Browsers without a PDF viewer download it and leave this text on screen.
      showInTab(tab, t('pdf.fileTitle'), t('pdf.ready'));
      tab.location.replace(url);
    }
  } catch (error) {
    tab?.close();
    throw error;
  }
}

/**
 * Hands the PDF of the week to the user: a new tab on web, the share sheet on
 * native. Call it straight from the tap. Rejects when there is no PDF.
 */
export async function openPlanPdf(range: PlanRange | null): Promise<void> {
  if (Platform.OS === 'web') return openOnWeb(range);

  await shareFile({
    filename: filenameFor(range),
    content: new Uint8Array(await getPlanPdf(range)),
    title: t('pdf.fileTitle'),
    mimeType: 'application/pdf',
    UTI: 'com.adobe.pdf',
  });
}
