# NUTRI-011: Imágenes del catálogo (recetas y ejercicios)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (el diseño nuevo y la demo se apoyan en fotos)

## Problema

El rediseño usa fotos en las tarjetas de comidas, entrenos y en el backoffice.
`recipes.image_url` y `exercises.image_url` existen y el admin permite pegar una
URL, pero el seed del catálogo (NUTRI-007) no trae imágenes y no hay criterio
de origen/licencia ni de formato. En la práctica, todas las tarjetas saldrían
sin foto.

## Objetivo

Que el catálogo tenga imágenes coherentes y con licencia válida, y que la app y
el admin se comporten bien cuando falta una.

## Alcance

### Dentro
- Decidir en la spec el **origen provisional** de las imágenes (banco con
  licencia comercial tipo Unsplash, fotos propias…) hasta la plantilla de marca
  con IA del MVP 3, y registrar el origen/autor por imagen.
- Formato y encuadre comunes (relación de aspecto única, tamaño máximo) según
  `docs/08-diseno/diseno-y-ux.md §Imágenes de catálogo`.
- Poblar `image_url` del seed de recetas y ejercicios.
- Validación de formato de URL en el modelo/admin; vista previa en el formulario del admin.
- Fallback de marca definido para `image_url` vacío (lo consumen NUTRI-014/015/020).
- **Preparado para la IA (MVP 3 · épica B+C):** a futuro la IA propondrá platos
  con foto que se guardan como borrador y el equipo marca como disponibles o no.
  El registro de origen de imagen debe distinguir stock / propia / IA y
  convivir con `status` + `ai_origin` existentes, para que las imágenes de IA
  entren por el mismo flujo de revisión sin migración nueva.
- Tests: validaciones y seed idempotente.

### Fuera
- Subida de archivos con Active Storage (valorar con fotos de progreso, épica MVP1 · C3).
- Generación de imágenes con IA (MVP 3).

## Criterios de aceptación
- Todas las recetas y ejercicios del seed tienen imagen con origen registrado.
- Ninguna pantalla se rompe con `image_url` nulo.

## Referencias
- `docs/08-diseno/diseno-y-ux.md` (§Imágenes de catálogo).
- `tasks/done/NUTRI-007-seed-catalogo.md`.
