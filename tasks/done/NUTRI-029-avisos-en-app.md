# NUTRI-029: Avisos dentro de la app

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja-media · **Depende de:** NUTRI-010 · **Relacionado:** NUTRI-038 (push)

## Problema

El diseño de Hoy tiene una campana con indicador de "nuevo". Hoy no existe
ningún sitio donde el usuario vea lo que ha pasado con su plan: que el check-in
está pendiente, que el plan de la semana se ha generado o ajustado, o que una
lesión nueva ha cambiado ejercicios (R11).

## Objetivo

Una lista de avisos dentro de la app, con no leídos, que funcione aunque el
usuario no active las notificaciones push.

## Alcance

### Dentro
- Modelo aditivo de avisos por usuario (tipo, payload, leído), con textos vía
  i18n en el cliente o el backend (decidir en la spec).
- Generar avisos en los puntos que ya existen: plan generado, check-in procesado
  (resumen del ajuste), check-in pendiente de la semana.
- API: listar, marcar leído/todos leídos (Pundit).
- Mobile: campana con contador en Hoy → pantalla "Avisos" con filas grandes que
  llevan al sitio correspondiente (check-in, plan, progreso).
- Si NUTRI-038 existe, la push y el aviso comparten origen (no duplicar lógica).
- Tests: generación de avisos, API, pantalla.

### Fuera
- Avisos de marketing o de logros.

## Criterios de aceptación
- Tras procesar un check-in aparece un aviso no leído con el resumen del ajuste.
- Abrir el aviso lleva a la pantalla correspondiente y lo marca como leído.

## Referencias
- Canvas de diseño: artboard **Hoy** (campana).
