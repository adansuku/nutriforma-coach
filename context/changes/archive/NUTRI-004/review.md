# Review: NUTRI-004

## Pre-review checks (review-checks.sh)
- ✓ Diff no vacío.
- ⚠︎ El check "Files to touch declared in diff" se salta en macOS: el guardrail
  usa `awk` con `match($0, re, arr)` (3 args, extensión GNU) y el `awk` de BSD
  falla con `syntax error`. Es un bug del propio guardrail de NovaSpec en macOS,
  no de este ticket. No bloqueante.
- ℹ︎ Sin script `lint`/`test` en `mobile/` (llegan en NUTRI-003) — se saltan.
- Exit 0.

## Spec compliance
- [✓] Orden env → plataforma → default: implementado en `resolveApiBase` (`base-url.ts:16-39`).
- [✓] Android emulador → `10.0.2.2:5002`: `base-url.ts:28`.
- [✓] Device físico deriva IP del `hostUri` de Expo, puerto forzado 5002: `base-url.ts:30-31`.
- [✓] Fallback localhost + `console.warn` en dev: `base-url.ts:33-38`.
- [✓] `EXPO_PUBLIC_API_BASE` siempre gana: `base-url.ts:17-18` + wrapper `base-url.ts:42-47`.
- [✓] Ternario muerto eliminado de `client.ts`: ahora importa/re-exporta `API_BASE`.
- [✓] Función pura + test unitario: `base-url.test.ts` (6 casos), verificado con `npx tsx` (6/6 OK).
- [✓] README documenta cómo apuntar a otro backend: `mobile/README.md` (sección "Apuntar a otro backend").
- [✓] Caso web intacto (no romper lo que ya funcionaba): `web → localhost:5002`; `expo export --platform web` bundlea sin errores.

## Conventions
- Sin dead code, sin imports huérfanos (`Platform` eliminado de `client.ts`).
- El único `console.warn` es intencional, en rama de fallback y con `eslint-disable-next-line no-console`.
- Estilo y nombres consistentes con el resto de `src/api/`.

## Decisions
- Sin conflictos con decisiones vivas en `context/decisions/`.
- Desviación menor y justificada respecto al proposal: éste describía "iOS-sim →
  localhost" por plataforma; la implementación usa "iOS **con** `hostUri` → deriva
  IP; **sin** `hostUri` → localhost". Motivo: un iPhone físico también reporta
  `platform === 'ios'`, así que la regla por-plataforma pura habría enviado el
  dispositivo físico a localhost (su propio teléfono) — incumpliendo el success
  criterion "conecta desde móvil físico". La `hostUri` es la señal fiable de
  "servido por Metro". La desviación cumple mejor el criterio, no lo viola.

## Risks
- Ninguno relevante. Reversible por commit; el backend no cambia.
- `tsconfig.json` excluye `*.test.ts(x)` del `tsc` del app hasta que exista jest
  (NUTRI-003), que tendrá su propia config incluyéndolos. Razonable y acotado.

## Blockers
- Ninguno.

## Suggestions
- (Fuera de scope) Arreglar el `awk` de `novaspec/guardrails/review-checks.sh`
  para que el check de "Files to touch" funcione también en macOS/BSD.

## Verdict
✓ Ready for /nova-wrap
