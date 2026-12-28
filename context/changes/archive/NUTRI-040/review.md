# Review: NUTRI-040

Static review (diff and code reading). Docker is broken on this machine, so no tests or app were run here; the full suite (4956 examples) passed before the docs commits, as reported by the caller.

## Pre-review checks
`review-checks.sh NUTRI-040 master` exit status was not a failure: diff non-empty; no lint or test script. Its "Files to touch" check did not really run: the `awk` script has a syntax error on macOS awk (3-argument `match`), so it reports "no section" and skips.

## Spec compliance
- [✓] Menu «Manuales» with index and detail; create, edit and delete from the panel.
- [✓] Permissions: any staff reads/creates/edits, only superadmin deletes; coaches redirected.
- [✓] Index by fixed category order, then position and title; empty state; `key` not taken from the form.
- [✓] 422 on blank/unknown values, backoffice 404 on unknown id, sanitized Markdown (allowlist).
- [✓] `manual:seed` idempotent, run by `db:seed`; 21 seed entries; user manual chapter, captures and schema doc.
- [✗ partial] Seed content accuracy: some entries state things the code does not do (below).

## Conventions
- No issues found: i18n es/en in step, additive migration, thin controller, specs for model, policy, helper, service and requests.

## Decisions
- No conflicts (`backoffice-erb-propio` followed).

## Risks
- Existing databases do not get the entries on deploy: the entrypoint runs `db:prepare`, which seeds only a new database. Run `bin/rails manual:seed` after deploying.
- The seed never overwrites: fix the files before the first seed of each environment; where already seeded (e.g. a dev DB), edit in the panel.
- New gems: dev images need `bin/dev build`.

## Blockers
- None.

## Suggestions

### Manual corrections (`backend/db/manual/`), to fix before wrap
1. `perfil-dietas-alergias.md`: «El staff lo consulta en Usuarios» is misleading: the user page (`backoffice/users/show.html.erb`) shows goal, sport, level, days, minutes, equipment, secondary goal and aversions, but not diet, allergies, physical data or meal times. Proposed: «En **Usuarios** el staff ve objetivo, deporte, nivel, días, minutos, material, objetivo secundario y aversiones. La dieta, las alergias y los datos físicos no se muestran.»
2. `perfil-dietas-alergias.md` / `motor-nutricion.md`: «Si cambia un dato que afecta al plan, se rehace la semana en curso» omits that from the second week the calories are not recalculated: `GenerateNutritionPlan#macro_targets` takes the previous week's `target_kcal` with delta 0, so a new weight or goal keeps the calories (macros and recipes are redone). Add: «Desde la segunda semana las calorías no se recalculan: se mantienen las de la semana anterior.» (The behaviour itself may deserve a ticket; it predates this change.)
3. `vinculo-entrenador-cliente.md`: «Solo se ven los datos del cliente mientras el vínculo está activo» is false for messages: `ConversationPolicy` keeps archived conversations readable by the team. Proposed: «…mientras el vínculo está activo, salvo la conversación, que queda en solo lectura.»
4. `motor-entreno.md`: «La app calcula al mostrarlas el calentamiento…» — the server computes it (`Rules::RunSessionGuide`). Proposed: «El servidor lo calcula al mostrarlas.»
5. `objetivos-fases.md` («nunca sube el volumen») and `check-in-ajuste.md` («El volumen nunca sube en la fase de puesta a punto»): true only for the engine; a coach's **Modificar** allows up to +30 % with no taper check (`Checkins::DecideReview`). Proposed: «El motor nunca sube el volumen…; el entrenador sí puede al modificar la propuesta.»

### Minor wording
- `cuentas-privacidad.md`: the app menu reads «Aviso legal y privacidad», not «Legal».
- `seguimiento.md`: after a regeneration the marks still count for the streak, but the new items appear unmarked.
- `catalogos.md` (useful omission): allergens of global foods are free text with no validation (`Food` validates only organization foods). A typo means no exclusion; list the exact values `huevo, lactosa, frutos_secos, marisco, gluten`.

### Code
- None required.

## Verdict
✓ Ready for /nova-wrap (no code blockers; manual corrections 1–5 recommended first)
