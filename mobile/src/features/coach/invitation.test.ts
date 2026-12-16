import { ApiError } from '@/api/client';
import {
  coachDisplayName,
  coachErrorMessage,
  emailMismatch,
  formatExpires,
  formatSince,
  invitationStatusMessage,
  isCoachManaged,
  isValidInvitationCode,
  normalizeInvitationCode,
} from './invitation';

const coach = { id: 'cc1', coach_name: 'Ana', organization_name: 'Ana Training', since: null };

describe('normalizeInvitationCode', () => {
  it('trims, drops spaces and dashes and uppercases', () => {
    expect(normalizeInvitationCode('  k7px 9qam ')).toBe('K7PX9QAM');
    expect(normalizeInvitationCode('k7px-9qam')).toBe('K7PX9QAM');
  });

  it('extracts the code from a pasted invite link', () => {
    expect(normalizeInvitationCode('nutriforma://join/k7px9qam')).toBe('K7PX9QAM');
    expect(normalizeInvitationCode('https://app.nutriforma.test/join/K7PX9QAM?utm=x')).toBe('K7PX9QAM');
  });
});

describe('isValidInvitationCode', () => {
  it('accepts exactly 8 uppercase letters or digits', () => {
    expect(isValidInvitationCode('K7PX9QAM')).toBe(true);
    expect(isValidInvitationCode('K7PX9QA')).toBe(false);
    expect(isValidInvitationCode('K7PX9QAMX')).toBe(false);
    expect(isValidInvitationCode('k7px9qam')).toBe(false);
    expect(isValidInvitationCode('K7PX9QA!')).toBe(false);
  });
});

describe('isCoachManaged', () => {
  it('is true only with a coach that keeps engine plans off', () => {
    expect(isCoachManaged({ coach: { ...coach, engine_plans: false } })).toBe(true);
    expect(isCoachManaged({ coach: { ...coach, engine_plans: true } })).toBe(false);
    expect(isCoachManaged({ coach: null })).toBe(false);
    expect(isCoachManaged({})).toBe(false);
    expect(isCoachManaged(null)).toBe(false);
  });
});

describe('invitationStatusMessage', () => {
  it('returns null for an open invitation and a reason otherwise', () => {
    expect(invitationStatusMessage('invited')).toBeNull();
    expect(invitationStatusMessage('expired')).toBe(
      'Esta invitación ha caducado. Pide a tu entrenador un código nuevo.',
    );
    expect(invitationStatusMessage('active')).toBe('Esta invitación ya se ha usado.');
    expect(invitationStatusMessage('archived')).toBe('Esta invitación ya no está disponible.');
  });
});

describe('dates', () => {
  it('formats the link start in words', () => {
    expect(formatSince('2026-12-01T12:00:00')).toBe('Contigo desde el 1 de diciembre de 2026');
    expect(formatSince(null)).toBeNull();
    expect(formatSince('not a date')).toBeNull();
  });

  it('formats the expiry in words', () => {
    expect(formatExpires('2026-12-23T12:00:00')).toBe('Caduca el 23 de diciembre.');
    expect(formatExpires(undefined)).toBeNull();
  });
});

describe('coachErrorMessage', () => {
  it('shows the API reason for business-rule rejections', () => {
    expect(coachErrorMessage(new ApiError(422, 'La invitación ha caducado'), 'coach.acceptError')).toBe(
      'La invitación ha caducado',
    );
  });

  it('maps 404 to an unknown code', () => {
    expect(coachErrorMessage(new ApiError(404, 'Not found'), 'coach.previewError')).toBe(
      'No encontramos ninguna invitación con ese código.',
    );
  });

  it('falls back to the screen message for anything else', () => {
    expect(coachErrorMessage(new ApiError(500, 'boom'), 'coach.acceptError')).toBe(
      'No pudimos aceptar la invitación. Inténtalo de nuevo.',
    );
    expect(coachErrorMessage(new Error('network'), 'coach.previewError')).toBe(
      'No pudimos comprobar el código. Inténtalo de nuevo.',
    );
  });
});

describe('emailMismatch', () => {
  it('compares case-insensitively and ignores open invitations', () => {
    expect(emailMismatch('Luis@X.com', 'luis@x.com')).toBe(false);
    expect(emailMismatch('luis@x.com', 'other@x.com')).toBe(true);
    expect(emailMismatch(null, 'other@x.com')).toBe(false);
    expect(emailMismatch('luis@x.com', undefined)).toBe(false);
  });
});

describe('coachDisplayName', () => {
  it('falls back when the coach account has no name', () => {
    expect(coachDisplayName('Ana')).toBe('Ana');
    expect(coachDisplayName(null)).toBe('Tu entrenador');
    expect(coachDisplayName('  ')).toBe('Tu entrenador');
  });
});
