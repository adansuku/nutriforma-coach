import { Platform } from 'react-native';
import * as plansApi from '@/api/plans';
import * as shareExport from '@/features/privacy/share-export';
import { openPlanPdf, pdfRange } from './plan-pdf';

jest.mock('@/api/plans');
jest.mock('@/features/privacy/share-export');

const mockGetPlanPdf = plansApi.getPlanPdf as jest.Mock;
const RANGE = { from: '2026-10-19', to: '2026-10-25' };
const content = new Uint8Array([37, 80, 68, 70]).buffer;
const realOS = Platform.OS;
const setOS = (value: string) => Object.defineProperty(Platform, 'OS', { value, configurable: true });

beforeEach(() => {
  jest.clearAllMocks();
  mockGetPlanPdf.mockResolvedValue(content);
});

afterAll(() => setOS(realOS));

describe('pdfRange', () => {
  const plan = (from: string, to: string, period?: plansApi.PlanPeriod) => ({ starts_on: from, ends_on: to, period });

  it('uses the training plan first, then the nutrition one', () => {
    const training = plan('2026-10-19', '2026-10-25', 'current');
    const nutrition = plan('2026-10-20', '2026-10-26', 'current');

    expect(pdfRange([training, nutrition])).toEqual(RANGE);
    expect(pdfRange([null, nutrition])).toEqual({ from: '2026-10-20', to: '2026-10-26' });
  });

  it('skips a past training plan when the nutrition one is in its week', () => {
    const training = plan('2026-10-12', '2026-10-18', 'finished');

    expect(pdfRange([training, plan(RANGE.from, RANGE.to, 'current')])).toEqual(RANGE);
  });

  it('is null without calendar dates, so the API picks the week', () => {
    expect(pdfRange([{ starts_on: '2026-10-19' }, null])).toBeNull();
  });
});

describe('openPlanPdf on native', () => {
  it.each(['ios', 'android'])('shares the file from the system sheet (%s)', async (os) => {
    setOS(os);

    await openPlanPdf(RANGE);

    expect(mockGetPlanPdf).toHaveBeenCalledWith(RANGE);
    expect(shareExport.shareFile).toHaveBeenCalledWith({
      filename: 'nutriforma-plan-2026-10-19.pdf',
      content: new Uint8Array([37, 80, 68, 70]),
      title: 'Mi semana en Nutriforma',
      mimeType: 'application/pdf',
      UTI: 'com.adobe.pdf',
    });
  });

  it('rejects and shares nothing when the request fails', async () => {
    setOS('ios');
    mockGetPlanPdf.mockRejectedValue(new Error('offline'));

    await expect(openPlanPdf(null)).rejects.toThrow('offline');
    expect(shareExport.shareFile).not.toHaveBeenCalled();
  });
});

describe('openPlanPdf on web', () => {
  const makeTab = () => ({
    closed: false,
    close: jest.fn(),
    location: { replace: jest.fn() },
    document: { title: '', body: { textContent: '' } },
  });
  let tab: ReturnType<typeof makeTab>;
  let open: jest.Mock;
  let urls = 0;
  const createObjectURL = jest.fn((_blob: Blob) => `blob:${++urls}`);
  const revokeObjectURL = jest.fn();
  const realOpen = window.open;
  const { createObjectURL: realCreate, revokeObjectURL: realRevoke } = URL;

  beforeEach(() => {
    setOS('web');
    tab = makeTab();
    open = jest.fn(() => tab);
    window.open = open as unknown as typeof window.open;
    Object.assign(URL, { createObjectURL, revokeObjectURL });
  });

  afterAll(() => {
    window.open = realOpen;
    Object.assign(URL, { createObjectURL: realCreate, revokeObjectURL: realRevoke });
  });

  it('opens the tab within the tap and sends it to the PDF later', async () => {
    const done = openPlanPdf(RANGE);

    // Nothing has been awaited yet: popup blockers would stop a later tab.
    expect(open).toHaveBeenCalledWith('', '_blank');
    expect(tab.document.body.textContent).toBe('Preparando el PDF…');
    expect(tab.location.replace).not.toHaveBeenCalled();

    await done;

    expect(createObjectURL.mock.calls[0][0].type).toBe('application/pdf');
    expect(tab.location.replace).toHaveBeenCalledWith(createObjectURL.mock.results[0].value);
    expect(shareExport.downloadUrl).not.toHaveBeenCalled();
    // What stays on screen when the browser downloads PDFs instead of showing them.
    expect(tab.document.body.textContent).toMatch(/Tu PDF está listo/);
  });

  it('keeps the URL alive until the next PDF replaces it', async () => {
    await openPlanPdf(RANGE);
    const first = createObjectURL.mock.results[0].value;
    expect(revokeObjectURL).not.toHaveBeenCalledWith(first);

    await openPlanPdf(RANGE);
    expect(revokeObjectURL).toHaveBeenCalledWith(first);
  });

  it('closes the tab and rejects when the request fails', async () => {
    mockGetPlanPdf.mockRejectedValue(new Error('offline'));

    await expect(openPlanPdf(RANGE)).rejects.toThrow('offline');
    expect(tab.close).toHaveBeenCalled();
    expect(tab.location.replace).not.toHaveBeenCalled();
  });

  it('downloads the file when the browser blocks the tab', async () => {
    open.mockReturnValue(null);

    await openPlanPdf(RANGE);

    expect(shareExport.downloadUrl).toHaveBeenCalledWith(
      createObjectURL.mock.results[0].value,
      'nutriforma-plan-2026-10-19.pdf',
    );
  });

  it('does nothing more when the user closed the tab meanwhile', async () => {
    const done = openPlanPdf(RANGE);
    tab.closed = true;
    await done;

    expect(tab.location.replace).not.toHaveBeenCalled();
    expect(shareExport.downloadUrl).not.toHaveBeenCalled();
  });
});
