# NUTRI-017: Progreso y Perfil

## Story
Como usuario quiero ver de un vistazo cómo voy y qué me queda para mi objetivo,
y recorrer mi perfil sin perderme.

## Goal
Progreso con la cifra de peso protagonista, gráficas legibles y tarjeta de
objetivo; Perfil como lista agrupada con filas grandes.

## Context
Ambas pantallas funcionan desde NUTRI-009 con el estilo antiguo. El canvas (§7–8)
pide cifra grande, chip de variación, gráficas con descripción accesible, tarjeta
de objetivo y perfil agrupado. `GET /progress` acepta `from`/`to`; `GET
/profiles/goals` ya existe (backend NUTRI-013) sin cliente mobile.

## Scope
### In scope
- **Progreso**: cifra de peso grande con chip de variación, fecha de la última
  medida, selector 4/8/12 semanas, gráfica por serie con descripción textual
  accesible, botón y hoja «Registrar medida».
- **Objetivo** (solo lectura): foto/monograma, prueba, fecha, semanas restantes y
  mensaje de viabilidad del motor; sin objetivo, invitación.
- **Perfil**: tarjeta con nombre, email y plan; grupos Mis datos / Salud / Cuenta
  con filas de icono + texto.
- Lesiones: cabecera con el componente del sistema visual.

### Out of scope
- Cumplimiento, racha y microbiota (NUTRI-025); crear objetivo (NUTRI-028);
  fotos de progreso (C3).

## Closed decisions
- **Objetivo sin foto**: el contrato no tiene imagen; `PhotoCard` pinta el
  monograma de la prueba en vez de inventar una URL.
- **Sin CTA de crear objetivo**: su pantalla es NUTRI-028. Se muestra la
  invitación sin botón para no dejar un botón muerto.
- **Sin fila «Objetivo» en Perfil**: no hay pantalla de detalle hasta 028.
- **Variación de peso = última medida − anterior**, no «esta semana»: las
  medidas no son semanales. Se etiqueta como «desde la última medida».
- **`weeks_available` del API** manda sobre cualquier cálculo local.
- **Series**: solo peso, adherencia, rendimiento y energía (lo que devuelve
  `ProgressQuery`); microbiota no se pinta.

## Expected behavior
- Normal: con medidas se ve peso, chip, fecha, gráficas y objetivo.
- Edge: sin medidas → estado vacío + registrar; sin objetivo → invitación.
- Edge: una sola medida → sin chip (no hay variación).
- Failure: fallo al guardar una medida → mensaje en la hoja y no se cierra.

## Success criteria
- La gráfica tiene alternativa textual (`accessibilityLabel` con extremos).
- Ningún dato inventado: sin medidas/objetivo se muestra estado vacío.
- `npm test`, `typecheck`, `lint` en verde.

## Architectural impact
- Affected services: mobile only.
- Referenced decisions: —
- Requires a new decision?: no

## Verification without automated tests
1. Registrar una medida y ver el peso y el chip actualizados sin recargar.
2. Cambiar el rango y comprobar que las gráficas se recargan.
3. Con lector de pantalla, oír la descripción de cada gráfica.
4. Perfil: recorrer los tres grupos y cerrar sesión.
