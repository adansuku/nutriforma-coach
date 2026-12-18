# HZ-014: El cliente ve el plan con N días de antelación

- **Área:** backend + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟡 bajo · **Esfuerzo:** S

## Qué hace Harbiz

Un ajuste de la cuenta elige si el cliente ve toda su programación futura o
solo los próximos N días.

## Problema para el entrenador

Si el entrenador prepara un mes entero, el cliente puede adelantarse,
desmotivarse al ver todo el bloque o comentar sesiones que aún se van a
cambiar. Hoy en Nutriforma lo que escribe el entrenador lo ve el cliente al
momento.

## Propuesta para Nutriforma

- Ajuste por organización, con excepción por cliente: «El cliente ve: todo /
  los próximos N días» (por defecto, todo, como hoy).
- La API del deportista (`/v1/plans`, días y sesiones) filtra por la ventana.
  El panel no cambia.
- Al cambiar la ventana no se borra nada; solo cambia lo que se ve.

## Alcance

### Dentro
- Columna aditiva en `organizations` y `coach_clients`, filtro en los
  serializers y query objects del deportista, e i18n del ajuste.

### Fuera
- Publicación programada de bloques.

## Criterios de aceptación
- Con N = 7, la app no muestra sesiones a más de 7 días, aunque existan.
- Los avisos de plan actualizado no hablan de sesiones que el cliente aún no
  ve.

## Relación con el backlog
- Toca NUTRI-054 (plan del entrenador en la app) y NUTRI-023 (plan por fecha).
