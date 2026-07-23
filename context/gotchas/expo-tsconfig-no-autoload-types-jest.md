# El tsconfig base de Expo no auto-carga @types/jest

Con `moduleResolution: "bundler"` (el que usa `expo/tsconfig.base`), instalar
`@types/jest` no basta para que `tsc` reconozca `describe`/`it`/`expect` en
los `.test.ts`. El error es críptico: `Cannot find name 'describe'` sugiriendo
instalar `@types/jest` — aunque ya esté instalado.

Fix: declarar explícitamente `"types": ["jest"]` en `compilerOptions` del
`tsconfig.json` de `mobile/`. Efecto colateral: esto también deja de
auto-incluir otros `@types/*` globales (p. ej. `@types/node`) — no es un
problema aquí porque React/RN/Expo se tipan vía el import graph, no por
inclusión ambiental global (verificado con `tsc --noEmit` limpio en todo el
proyecto).

Ver `mobile/tsconfig.json` y `context/changes/archive/NUTRI-003/`.
