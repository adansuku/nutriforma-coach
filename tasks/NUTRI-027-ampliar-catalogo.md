# NUTRI-027: Ampliar el catálogo para que los planes tengan variedad

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media-alta (calidad visible en la demo) · **Va con:** NUTRI-011 (imágenes)

## Problema

El seed de NUTRI-007 (`lib/tasks/catalog.rake`) trae un catálogo mínimo
(~54 alimentos y unas pocas decenas entre recetas y ejercicios). Con eso el
generador repite platos y ejercicios a lo largo de la semana y entre semanas, y
las sustituciones apenas tienen alternativas. En una demo se nota enseguida.

## Objetivo

Un catálogo suficiente para que una semana tenga variedad real y "Cambiar"
ofrezca siempre al menos 2–3 alternativas razonables.

## Alcance

### Dentro
- Definir en la spec el mínimo por categoría (p. ej. recetas por tipo de
  comida × objetivo, ejercicios por deporte × nivel × material × grupo muscular).
- Ampliar recetas (con ingredientes vía `recipe_foods`, instrucciones, tags de
  microbiota y alérgenos) y ejercicios (con instrucciones y material),
  publicados, con imagen (NUTRI-011).
- Mantener el seed idempotente; ampliar alimentos solo los que pidan las recetas.
- Specs: el generador no repite la misma receta más de N veces por semana con
  el catálogo base; cada ejercicio tiene al menos una alternativa del mismo grupo.

### Fuera
- Generación de catálogo con IA (MVP 3 · épica B) — este ticket es curado a mano.

## Criterios de aceptación
- Una semana generada para cada objetivo muestra variedad (umbral definido en la spec).
- "Cambiar" ofrece alternativas en todas las comidas y ejercicios del plan de demo.

## Referencias
- `lib/tasks/catalog.rake`, `tasks/done/NUTRI-007-seed-catalogo.md`.
