# Jest no parsea imports de CSS — hace falta moduleNameMapper

`src/constants/theme.ts` tiene `import '@/global.css'` (side-effect, para el
export web). Cualquier test que renderice un componente real (no solo
`renderHook`) y que arrastre ese import — por ejemplo importar una pantalla de
`src/app/` — hace que Jest intente parsear el CSS como JS y falle con
`SyntaxError: Unexpected token ':'`.

Fix: mapear `*.css` a un mock vacío en la config de jest (`package.json`):
```json
"moduleNameMapper": { "\\.css$": "<rootDir>/jest.css-mock.js" }
```
con `jest.css-mock.js` exportando `{}`. Solo hacía falta un archivo así porque
hasta NUTRI-008 ningún test había renderizado una pantalla real de `src/app/`
(los tests previos solo usaban `renderHook` sobre hooks/contexto, sin montar
componentes que importaran `theme.ts`).

Ver `mobile/jest.css-mock.js` y `mobile/package.json` (`jest.moduleNameMapper`).
