# Épica MVP1 — huecos pendientes

- **Fase:** MVP 1 · **Estado:** 🟡 abierta (accionable ya, sin bloqueos externos)

## Qué es

Cosas que `documento-maestro.md §10-11` mete en el MVP 1 pero que el backlog
actual (NUTRI-001…023) no cubre del todo. No son fase nueva: es cerrar el MVP 1.

## Candidatos a ticket

> **2026-10-25:** C1 + C2 convertidos en ticket → **NUTRI-022** (dieta y alergias en el generador).

### C1 — Adaptaciones dietéticas en el generador (veg / sin gluten / sin lactosa)
- `documento-maestro.md §11` las lista como entrada del formulario. `PROFILE`
  ya tiene `diet_prefs` (existe en el esquema), pero **el generador de nutrición
  no las respeta todavía** (verificar en `NutritionPlanBuilder`).
- Las recetas tienen `allergens` (array) y hay `tags` de microbiota → material
  para filtrar sin modelo nuevo.
- Área: backend (motor). Prioridad sugerida: 🟠 media. Sin dependencia externa.

### C2 — Alergias como restricción dura del generador
- `PROFILE.allergies` y `recipes.allergens` ya existen en el esquema. Falta la
  lógica que **excluye** recetas con un alérgeno declarado — es seguridad, no
  preferencia. Se solapa parcialmente con C1 pero es más estricto (nunca servir).
- Área: backend. Prioridad: 🔴 alta (seguridad alimentaria). Sin dependencia.

### C3 — Fotos de progreso
- `documento-maestro.md §10` incluye "fotos" en seguimiento; NUTRI-009 hizo
  peso/medidas y dejó fotos fuera. Hay `photo_url` en el esquema (medidas).
- Implica subida de imágenes (almacenamiento — decidir: Active Storage local vs
  S3-compatible), no solo un endpoint. Área: backend+mobile. Prioridad: 🟡 baja.

## Notas de esquema (ya preparado)
- `profiles.diet_prefs`, `profiles.allergies`, `foods.allergens`,
  `recipes.allergens`, `measurements.photo_url` **ya existen**. C1/C2 son
  sobre todo lógica de generador, no migración.
- ⚠️ Ojo con los nombres: el doc habla de campos en español; el código usa
  inglés (`CLAUDE.md`). Buscar `diet_prefs`/`allergies`, no "aversiones".

## Relación con el backlog vivo
- NUTRI-041 (aversiones en texto libre) y NUTRI-042 (objetivo secundario) tocan
  el mismo formulario de perfil. Conviene agrupar C1/C2 con ellos si se abordan
  juntos, para tocar `NutritionPlanBuilder` una sola vez.
