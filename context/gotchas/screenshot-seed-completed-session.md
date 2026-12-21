# The screenshot seed must leave the captured session pending

**Symptom:** `cliente-entreno` times out waiting for «ejercicios hechos» and
`cliente-cambiar-ejercicio` cannot click «Cambiar». The page shows
«Entreno completado» and «Sesión completada» instead of the exercise list.

**Cause:** the dev DB keeps completions across runs. A session completed by hand
(or by an earlier capture) stays completed, and a completed session hides the
counter «N de M ejercicios hechos» and the «Cambiar» links.

**Fix (NUTRI-112):** `ensureCompletions` in `tools/screenshots/seed.mjs` now sends
`DELETE /sessions/:id/completion` and un-completes the exercises beyond the first
ones before marking, so the captured session is always pending with the first
exercises done. The DELETEs are idempotent.
