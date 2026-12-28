# HZ-015: Logros e hitos para el deportista

- **Área:** backend + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟡 bajo · **Esfuerzo:** M

## Qué hace Harbiz

Tiene logros en tres categorías: trofeos, hitos (5, 15, 30, 50, 100 y 200
entrenos o sesiones de cardio completadas) y cumplimiento. El profesional
puede crear logros propios. En la ficha del cliente se ven los conseguidos,
con su fecha, y el progreso hacia el siguiente.

## Problema para el entrenador

Felicitar los hitos de cada cliente es otro mensaje manual que casi nunca se
escribe, aunque ayuda a que el cliente siga.

## Propuesta para Nutriforma

1. Hitos calculados por el backend a partir de `completions` y del
   cumplimiento (NUTRI-024/025): sesiones totales, semanas seguidas
   cumpliendo, rachas, primer check-in, objetivo de peso o de medida alcanzado
   (HZ-008). Catálogo fijo con i18n; logros propios de la organización más
   adelante.
2. En la app: tarjeta de logro con microanimación (respetando
   `prefers-reduced-motion`) y lista en Progreso.
3. Al entrenador le llega un aviso y, si lo tiene activado, se envía un
   mensaje automático de felicitación con su plantilla (HZ-009).

## Alcance

### Dentro
- Tabla `achievements` (usuario, clave, fecha), cálculo idempotente en job o
  al marcar como hecho, pantalla en la app y aviso.

### Fuera
- Rankings entre clientes (HZ-017), logros propios con reglas libres.

## Criterios de aceptación
- Marcar la quinta sesión desbloquea el hito una sola vez y lo enseña en la app.
- Desmarcar no duplica ni rompe el hito.

## Relación con el backlog
- Amplía NUTRI-025 (racha y cumplimiento) y NUTRI-017 (Progreso).
