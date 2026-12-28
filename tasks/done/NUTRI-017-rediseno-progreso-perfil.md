# NUTRI-017: Rediseño de Progreso y Perfil

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🟡 baja-media · **Depende de:** NUTRI-010 · **Se enriquece con:** NUTRI-028 (objetivo con fecha en la app; backend NUTRI-013 ya hecho), NUTRI-025 (racha y cumplimiento)

## Problema

Progreso (NUTRI-009) y Perfil funcionan pero con el estilo antiguo: gráfica
pequeña, cifras poco destacadas y sin un "para qué" visible (el objetivo).

## Objetivo

Que Progreso motive de un vistazo y que Perfil sea fácil de recorrer, con el
sistema visual claro.

## Alcance

### Dentro
- **Progreso**: cifra de peso actual grande + variación en chip; gráfica de
  tendencia limpia (línea + área suave, ejes legibles ≥ 13 px, descripción
  accesible); botón "Registrar medida".
- Tarjeta de **objetivo** con foto y semanas restantes si existe objetivo con
  fecha (datos de NUTRI-013; creación en NUTRI-028); si no, invitación a crear uno.
- Bloques de **cumplimiento semanal**, entrenos hechos y racha **solo** si NUTRI-025 está hecho.
- **Perfil**: lista agrupada (Mis datos, Lesiones, Objetivo, Cuenta) con filas
  grandes de icono + texto; editar perfil y lesiones con el nuevo estilo.
- Tests de estados (sin medidas, con medidas, con/sin objetivo).

### Fuera
- Fotos de progreso (épica MVP1 · C3).
- Nuevas métricas de backend (van en NUTRI-025).

## Criterios de aceptación
- La gráfica tiene alternativa textual accesible.
- Ningún dato de la pantalla es inventado: los bloques sin datos no se muestran o muestran estado vacío.

## Referencias
- Canvas de diseño: artboard **Progreso**.
