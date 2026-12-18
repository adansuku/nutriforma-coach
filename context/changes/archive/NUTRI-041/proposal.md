# NUTRI-041 — Free-text food aversions on the profile (spec)

## Decisions (provisional where marked)
- New column `profiles.food_aversions` (text, nullable, additive). Not touching `diet_prefs`/`allergies`.
- Model validation: max 1000 chars (🟡 provisional); blank normalized to nil.
- API: `food_aversions` accepted by `POST/PUT /v1/profile`, returned by ProfileSerializer.
- Mobile: multiline text field in the onboarding wizard (diet step) and in edit-profile; `ProfileInput`/`Profile` types extended; i18n in es.
- Backoffice: shown in the client ficha (`panel/clients/_overview`, diet section) and wherever profile is shown to staff (Backoffice::Profiles if exists); i18n es/en.
- Out: generator filtering (MVP3 AI).
