# NUTRI-014: Pantalla "Hoy" (sustituye a Plan)

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🔴 alta (pantalla que el usuario abre cada día)
- **Depende de:** NUTRI-010 · **Usa:** NUTRI-011 (imágenes) · **Se completa con:** NUTRI-023 (día real del plan), NUTRI-024/025 (hecho + racha)

## Problema

`src/app/(app)/plan.tsx` muestra entreno y comidas como listas de texto, con
etiquetas abreviadas ("Prot", "Hidr") y sin jerarquía: no queda claro qué
toca hacer ahora. La pantalla que el usuario abre a diario debe responder de un
vistazo a "¿qué hago hoy?".

## Objetivo

Convertir Plan en **Hoy**: un panel del día con el entreno destacado, las
calorías, el avance del día, las comidas con foto y el aviso del check-in.

## Alcance

### Dentro
- Saludo + fecha.
- **Tarjeta de entreno de hoy** con foto, nombre, duración, nº de ejercicios y
  botón "Empezar entreno" → detalle (NUTRI-015). Día de descanso: estado propio.
- **Anillo de calorías** (consumidas / objetivo) → Comida del día.
- **Tu día**: pasos del día (comidas + entreno) con estado hecho/pendiente.
  Si NUTRI-024 aún no está, mostrar solo horario sin estado.
- **Comidas de hoy** en carrusel horizontal con foto, tipo, kcal y nombre.
- **Tarjeta de check-in** cuando toca (o falta ≤ 1 día) → Check-in.
- Bloque **racha** cuando exista NUTRI-025 (no inventar datos si no).
- Fallback de imagen cuando `image_url` es nulo (ilustración/placeholder de marca).
- Estado vacío "Aún no tienes plan" con botón "Generar mi plan".
- Textos vía i18n; sin abreviaturas.
- Tests de la pantalla (con plan, sin plan, día de descanso).

### Fuera
- Marcar como hecho (NUTRI-024) y racha (NUTRI-025) — aquí solo se pintan si existen.
- Detalle de entreno/comida (NUTRI-015).

## Criterios de aceptación
- Al abrir la app se ve el entreno y las comidas **del día real** (no el día 1).
- Toda acción principal es un botón ≥ 56 px con texto.
- La pantalla funciona sin imágenes y sin datos de racha.

## Referencias
- Canvas de diseño: artboard **Hoy**.
- `docs/08-diseno/diseno-y-ux.md` (§Sistema visual claro).
