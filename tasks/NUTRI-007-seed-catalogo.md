# NUTRI-007: Seed del catálogo (alimentos, recetas, ejercicios)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (sin catálogo, "auto-generar plan" da vacío → producto no demostrable)

## Problema

`db/seeds.rb` tiene **15 líneas** y solo crea el admin de desarrollo. No hay
ni un alimento, ni una receta, ni un ejercicio.

El generador de planes (`NutritionPlanBuilder`, `TrainingPlanBuilder`) construye
a partir del catálogo: con las tablas vacías, generar un plan da un resultado
vacío o falla. Es el bloqueante silencioso para probar el producto de punta a
punta — y para que NUTRI-001 (onboarding → "auto-generar plan") tenga sentido.

`docs/09-implementacion/plan-arranque.md` § Fase 2.4 lo pedía: *"Seed inicial del
catálogo (importar alimentos de USDA; recetas/ejercicios curados)"*.

## Objetivo

Un catálogo semilla suficiente para generar planes realistas en desarrollo y demo.

## Alcance

### Dentro
- Ejercicios curados cubriendo los grupos musculares y el material (`equipment`)
  que contempla el perfil, para que el builder tenga opciones en todos los casos.
- Recetas curadas con macros cacheados, cubriendo los tipos de comida y las
  etiquetas de microbiota (`docs/06-microbiota/`).
- Alimentos: importación desde USDA (o subconjunto curado) vía rake task idempotente.
- Todo con `status: published` — solo lo publicado llega al generador.
- Seeds **idempotentes** (`find_or_initialize_by`), como el admin actual.
- Separar seeds de desarrollo/demo de los datos base reales.

### Fuera
- Generación de catálogo con IA — es MVP 3 y va con revisión humana en el admin.
- Imágenes de catálogo (`docs/08-diseno/` define la plantilla de marca).

## Decisiones cerradas
- El catálogo **no tiene CRUD público**: se puebla desde el admin o desde seeds.
- Contenido IA entraría como `borrador`/`origen_ia` y no lo consume el generador.

## Criterios de aceptación
- `bin/rails db:seed` deja un catálogo con el que se puede generar un plan de
  entreno y uno de nutrición completos para un perfil de ejemplo.
- Ejecutarlo dos veces no duplica nada.
- Un perfil con material limitado (p. ej. solo peso corporal) también obtiene plan.

## Notas
- ⚠️ Nada destructivo: los seeds **no** borran datos existentes (`CLAUDE.md`).
