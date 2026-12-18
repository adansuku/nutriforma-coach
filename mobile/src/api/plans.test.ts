import { requestBinary } from './client';
import { getPlanPdf } from './plans';

jest.mock('./client');

describe('getPlanPdf', () => {
  it('asks for everything in the range', async () => {
    await getPlanPdf({ from: '2026-10-19', to: '2026-10-25' });

    expect(requestBinary).toHaveBeenCalledWith('/plans/pdf?from=2026-10-19&to=2026-10-25&include=all');
  });

  it('leaves the dates out so the API uses the current week', async () => {
    await getPlanPdf(null);

    expect(requestBinary).toHaveBeenCalledWith('/plans/pdf?include=all');
  });
});
