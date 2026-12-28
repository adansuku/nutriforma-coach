# `review-checks.sh` da un falso "pass" en macOS

`novaspec/guardrails/review-checks.sh` puede salir con **EXIT_CODE=0 sin haber
comprobado nada** en este repo. No te fíes de su verde.

Dos causas:

1. **`awk` GNU-only.** El check de "ficheros declarados presentes en el diff"
   usa `match($0, /re/, arr)` (tercer argumento array), extensión de GNU awk.
   El `awk` BSD de macOS falla con `illegal statement`, el bloque no produce
   salida y el script cae al camino "tasks.md has no 'Files to touch' section —
   skipping". Es decir: **se salta el check en silencio**, no lo pasa.
2. **Monorepo.** El script solo mira `npm run lint`/`npm test` en la raíz. Aquí
   no hay `package.json` raíz; los scripts viven en `mobile/`. Los salta.

## Cómo verificar de verdad
- Ficheros declarados: `git status --short` + `git diff --cached --name-only`
  a mano contra `## Files to touch` / `## New files` de tasks.md.
- Lint/test/typecheck: correrlos **dentro de `mobile/`** (`npm run typecheck`,
  `npm run lint`, `npm test`), no en la raíz.

Arreglo del propio script pendiente (reparar CI/tooling) — sin ticket asignado todavía; el NUTRI-024 que se citaba aquí nunca llegó a crearse y ese número es hoy otro ticket.
Descubierto revisando NUTRI-019.
