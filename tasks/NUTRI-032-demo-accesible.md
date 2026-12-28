# NUTRI-032: Demo accesible para clientes (app instalable/web + backend en staging)

- **Área:** mobile+infra · **Tipo de rama:** `chore`
- **Prioridad:** 🔴 alta para vender · **Depende de:** NUTRI-031 (staging), NUTRI-030 (datos de demo)

## Problema

Hoy la app solo funciona en local (Docker + Metro). Para vender hace falta
poder enseñarla en una reunión sin el portátil de desarrollo y, mejor aún,
**mandar un enlace** para que el cliente la pruebe en su móvil.

## Objetivo

Una demo siempre disponible: backend en staging con la cuenta de demo y una app
que el cliente puede abrir sin pasar por las stores.

## Alcance

### Dentro
- Apuntar la app a staging por configuración (NUTRI-004 ya la hace configurable).
- **Versión web** de la app (`expo export --platform web`) servida en una URL
  de staging — comprobar que las pantallas del rediseño funcionan en web.
- **Build interna** para móvil (EAS *internal distribution* / *preview*)
  instalable por enlace en iOS (TestFlight o ad hoc) y Android (APK). Revisar
  la doc de EAS para SDK 57.
- Acceso directo "Probar la demo" con la cuenta de demo (sin registrarse),
  solo en el entorno de staging.
- Reset nocturno de la cuenta de demo (`demo:seed`, NUTRI-030) para que
  siempre esté limpia.
- Guía corta en `README.dev.md`: cómo actualizar la demo.

### Fuera
- Publicación en stores (NUTRI-037).
- Pagos (NUTRI-036) y páginas legales (NUTRI-034/035) — se asume demo privada, no lanzamiento.

## Criterios de aceptación
- Un cliente abre un enlace y prueba la app (web o instalada) contra staging.
- La cuenta de demo está completa y se restablece sola cada día.

## Referencias
- `tasks/NUTRI-031-kamal-staging.md`, `tasks/NUTRI-037-publicacion-stores.md`.
