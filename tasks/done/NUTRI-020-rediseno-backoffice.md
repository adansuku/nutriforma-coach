# NUTRI-020: Rediseño visual del backoffice (sistema claro)

- **Área:** backend (admin web, ERB + Tailwind) · **Tipo de rama:** `refactor`
- **Prioridad:** 🟠 media · **Independiente** (puede ir en paralelo a los tickets de mobile)

## Problema

El panel interno (`app/views/layouts/backoffice*`, `app/views/backoffice/**`)
usa un raíl oscuro **solo con iconos** (hay que pasar el ratón para saber qué es
cada sección), sombras marcadas, emoji en textos ("👋", "✨") y textos a 13–14 px.
No comparte lenguaje visual con la app.

## Objetivo

Aplicar el sistema visual claro al backoffice para que sea igual de limpio y
legible que la app, y que cualquiera del equipo lo use sin aprendizaje.

## Alcance

### Dentro
- **Tokens** en `app/assets/tailwind/application.css` (variables CSS / `@theme`)
  alineados con `docs/08-diseno/diseno-y-ux.md §Sistema visual claro`;
  fuentes Barlow / Barlow Condensed.
- **Menú lateral claro con icono + texto** (Inicio, Recetas, Alimentos,
  Ejercicios, Usuarios, Revisar IA con contador, Cerrar sesión). En pantallas
  estrechas se apila arriba.
- **Inicio**: saludo, buscador, "Nueva receta", métricas en tarjetas `surface`,
  aviso de revisión IA (tono `draft`, sin emoji), últimas recetas con foto y
  estado, últimos usuarios y check-ins.
- Listados y formularios de recetas, alimentos, ejercicios y usuarios con los
  mismos tokens (campos 44–48 px, botones píldora, badges de estado/suscripción).
- **Buscador global** (hoy no existe): un campo en la cabecera que busca por
  nombre en recetas, ejercicios, alimentos y usuarios (email/nombre), con
  resultados agrupados por tipo. Query object + Pundit scope; sin dependencias nuevas.
- Quitar emoji de la UI; iconos SVG.
- Textos visibles vía i18n (los que hoy están hardcodeados en las vistas tocadas).
- Request specs de las vistas tocadas siguen verdes; foco visible en navegación por teclado.

### Fuera
- Manual interno (NUTRI-040).

## Criterios de aceptación
- Cada sección del menú tiene su nombre visible.
- Contraste ≥ 4.5:1 en todo el texto; sin emoji en la interfaz.
- Las vistas de catálogo muestran la imagen cuando `image_url` existe.
- El buscador encuentra una receta, un ejercicio y un usuario por nombre.

## Referencias
- Canvas de diseño: artboard **Backoffice · Inicio**.
- `docs/02-datos/esquema-bd.md` (panel de administración).
- Artifact: https://claude.ai/artifact/95vuqZEe7EibRUvV6QyRp5#page-dcb81aee8d83
