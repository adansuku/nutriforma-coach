# NUTRI-072: App — textos fuera de i18n y fallos de maquetación

- **Área:** mobile · **Tipo de rama:** `fix`
- **Prioridad:** 🟠 media · **Depende de:** —

## Problema

Las capturas del manual (NUTRI-063) sacaron a la luz defectos de la app:

**Textos escritos a mano en el código (incumplen la regla de i18n):**
- `injuries.tsx`: «Añadir lesión», «Eliminar», «Aún no tienes lesiones
  registradas», «Reintentar», «Se aplicará en tu próxima generación de plan.»…
- `edit-profile.tsx`: «Guardar cambios». `onboarding.tsx`: «Crear mi plan».
- `checkin.tsx`: el aviso clínico.

**Maquetación:**
- La etiqueta «Check-in» de la barra de pestañas se parte en dos líneas en móvil
  (390 px).
- El texto de calorías («2 000 / 2 213») es más ancho que el anillo y lo pisa
  (Hoy y Comida del día).
- Progreso en móvil: la unidad «kg» queda descolgada del número y la gráfica
  recorta el primer y el último punto.
- Lesiones: los chips de zona no tienen fondo ni borde; no parecen botones.
- En escritorio la app no tiene ancho máximo: las tarjetas y el botón «Empezar
  entreno» ocupan los 1440 px.

## Alcance

### Dentro
- Llevar esos textos al diccionario (`mobile/src/i18n/es.ts`) con sus tests.
- Corregir los cinco fallos de maquetación siguiendo `docs/08-diseno/sistema-visual.md`.
- Regenerar las capturas afectadas con `tools/screenshots/run.sh`.

### Fuera
- Cambios funcionales de las pantallas.

## Criterios de aceptación
- `grep` de cadenas visibles en esas pantallas no encuentra texto fuera de `t()`.
- Typecheck, lint, Jest y export web en verde; capturas del manual regeneradas.
