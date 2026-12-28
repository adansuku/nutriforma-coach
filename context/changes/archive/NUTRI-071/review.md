# Review: NUTRI-071

## Pre-review checks
- Gates in Docker: RSpec 2457 examples, 0 failures (98.49 %), RuboCop 543 files no offenses, Brakeman 0 warnings.
- Declared files vs diff checked by hand. Extra: `recipes_controller.rb` (comment only), `docs/manual/staff/catalogo.md` (text quoted the old comma field).

## Spec compliance
- [✓] `/admin/users/:id` profile card: «Rendimiento», «Trail», «Intermedio», «Gimnasio»; raw keys absent (Nokogiri on element text).
- [✓] Subscription badge «Gratis/Pro/Elite» (users show, users index, dashboard).
- [✓] Recipe card tags, exercise chips, food source badge translated via `Backoffice::ValuesHelper#value_label`.
- [✓] Recipe tags form → checkboxes over `Recipe::TAGS`; unknown saved tags kept; hidden blank clears all. Exercise muscle group → select over `Exercise::MUSCLE_GROUPS`; unknown saved value kept. Stored values unchanged (submit specs).
- [✓] Every vocabulary constant has es + en labels (`spec/config/backoffice_values_i18n_spec.rb`).
- [✓] Audit of the remaining backoffice views: no other raw closed value.
- [✓] 14 `staff-*` screenshots regenerated with `tools/screenshots/run.sh`; `staff/catalogo.md` wording updated.

## Notes (non-blocking)
- Food form allergens field still shows Spanish snake_case keys (`frutos_secos`) comma-separated; not English, out of scope.
- `backoffice.exercises.form.muscle_group_placeholder` no longer used; kept.

## Verdict
✓ ready to wrap.
