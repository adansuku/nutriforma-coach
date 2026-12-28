# Documentación — Nutriforma

Documentación de producto y técnica del proyecto Nutriforma (app de nutrición y entrenamiento personalizados con ajuste automático).

## Estructura

| Carpeta | Documento | Contenido |
|---|---|---|
| `01-producto/` | `documento-maestro.md` | Visión, público, diferenciación, alcance del MVP 1, roadmap y modelo de negocio |
| `02-datos/` | `esquema-bd.md` | Modelo de datos del MVP 1: entidades, campos y relaciones (aterrizado a PostgreSQL/Rails) + panel de administración |
| `03-api/` | `contrato-api.md` | Endpoints de la API que conectan la app con el servidor |
| `04-stack/` | `stack-tecnologico.md` | Stack cerrado: Rails 8 + PostgreSQL + Expo + Sidekiq + Stripe + admin propio (ERB), e ingeniería (Docker, RSpec, CI/CD con Kamal, monitorización) |
| `04-stack/` | `i18n.md` | Reparto de textos app/backend, diccionario tipado de la app y reglas de redacción |
| `05-reglas/` | `motor-reglas.md` | Fórmulas de calorías/macros, generación de entreno y lógica de ajuste del check-in (propuesta para el socio experto) |
| `05-reglas/` | `validacion-experto.md` | Baseline vigente de las preguntas abiertas del experto: escalas 1–5, día cumplido/racha, aversiones, objetivo secundario |
| `06-microbiota/` | `enfoque-microbiota.md` | Enfoque de nutrición para la microbiota (etiquetas + señales digestivas), acotado y seguro |
| `07-decisiones/` | `decisiones-modelado.md` | Resolución de las decisiones de modelado abiertas (recetas híbridas, check-in, sustituciones) |
| `07-decisiones/` | `planes-y-proveedores.md` | Planes y precios (Gratis/Pro/Elite), gating y proveedores (email, push, PDF, hosting, tiendas) |
| `08-diseno/` | `diseno-y-ux.md` | Directrices de diseño y UX, entregables visuales (wireframes, mockup vendible) y plantilla de imágenes de catálogo |
| `08-diseno/` | `sistema-visual.md` | Valores exactos de color, tipografía, radios, espaciado y componentes |
| `08-diseno/` | `canvas.md` | Composición de cada pantalla, volcada del canvas privado |
| `08-diseno/` | `imagenes.md` | Origen y licencia de las fotos, pool verificado, mapa ítem→foto y fallback de marca |
| `09-implementacion/` | `plan-arranque.md` | Hoja de ruta del MVP 1: estructura monorepo, fases y qué no depende del motor de reglas |
| `manual/` | `README.md` | Manual de usuario (cliente, entrenador y staff) con capturas generadas por `tools/screenshots/run.sh` |

## Pendiente de añadir

- Nada bloqueante. Las decisiones que frenaban el rediseño y el lanzamiento
  quedaron cerradas el 2026-10-25 (ver «Estado»).

## Estado

Stack cerrado (Rails + Expo). El motor de reglas tiene valores por defecto
implementados y cubiertos por specs; el socio experto los valida sobre producto
en uso (`05-reglas/validacion-experto.md`). El sistema visual, la composición de
pantallas, las imágenes de catálogo, el i18n y los planes/proveedores están
cerrados y son la fuente de verdad para ejecutar el backlog sin decisiones
pendientes.
