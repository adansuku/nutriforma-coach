# Plan + tasks: NUTRI-106

## Strategy
Extract field ranges/draft helpers from the wizard, reuse them in a new sectioned edit screen.
Reversible by revert (mobile only).

## Tasks
- [x] 1. Shared helpers `features/onboarding/fields.ts`; wizard: range message, sex help, header action — mobile
- [x] 2. Onboarding sign-out — `app/onboarding.tsx`
- [x] 3. Sectioned edit profile — `features/onboarding/edit-profile-screen.tsx` (route stays thin), i18n
- [x] 4. Jest tests for 1–3
- [x] 5. Screenshot config (`tools/screenshots/screens.json`, fill support)
- [x] 6. Test audit and gates
- [x] 7. Manual, screenshots, context
