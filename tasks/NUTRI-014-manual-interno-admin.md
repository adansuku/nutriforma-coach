# NUTRI-014: Manual interno en el panel de administración

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja

## Contexto

`CLAUDE.md` establece una regla de proyecto que **todavía no tiene soporte**:

> Al crear una funcionalidad nueva, mantener un **manual interno breve y sencillo**
> (en español) que explique qué hace cada parte. Ubicación: **un menú dentro del
> panel de administración del backend**, no en `docs/`.

Hoy el backoffice (`Backoffice::`) tiene dashboard, catálogos, usuarios y
`ai_review`, pero **no existe la sección de manuales**. Es decir, la regla no se
puede cumplir aunque se quiera.

## Objetivo

Una sección navegable en `/admin` donde el equipo consulte manuales por
funcionalidad, en español.

## Alcance

### Dentro
- Modelo para las entradas del manual (título, contenido, orden/categoría).
- Sección en el backoffice: índice + detalle, y edición desde el propio admin.
- Contenido en **español** (es documentación de equipo, no código).
- Seeds con los manuales de lo que ya existe: motor de reglas, check-in,
  catálogos, suscripciones.
- Permisos: quién edita (encaja con NUTRI-005).

### Fuera
- Versionado o histórico de cambios del manual.
- Exponerlo en la API pública — es interno.

## Decisiones abiertas
- ¿Contenido en Markdown renderizado, o editor enriquecido? Markdown es más
  simple y encaja con cómo ya se escribe la documentación.

## Criterios de aceptación
- Existe un menú "Manuales" en `/admin` con índice y detalle.
- Se puede crear y editar una entrada sin tocar código.
- Hay al menos una entrada por funcionalidad ya construida.

## Notas
- ⚠️ `CLAUDE.md` exige **preguntar siempre antes** de crear, leer o actualizar
  uno de estos manuales — incluso antes de abrirlo. Esa regla sigue aplicando
  al contenido una vez exista la sección.
