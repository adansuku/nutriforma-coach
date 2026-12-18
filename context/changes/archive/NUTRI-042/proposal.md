# NUTRI-042 — Free-text secondary goal on the profile (spec)

## Decisions (provisional where marked)
- New column `profiles.secondary_goal` (text, nullable, additive). Independent of `goal`.
- Model validation: max 120 chars (`docs/05-reglas/validacion-experto.md` §4); blank normalized to nil.
- API: `secondary_goal` accepted by `POST/PUT /v1/profile`, returned by ProfileSerializer.
- Changing only `secondary_goal` must NOT regenerate the active week (the generator ignores it) — same as food_aversions in UpdateProfile.
- Mobile: optional multiline field in the onboarding wizard (goal step) and in edit-profile; types + es i18n.
- Backoffice: shown in the coach panel client ficha (goal/overview) and the staff user ficha (`/admin/users/:id`); i18n es/en.
- Out: baremos, specific plans, rules-engine logic.
