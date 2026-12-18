# HZ-018: Agenda de sesiones presenciales y online, con reservas

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟡 bajo · **Esfuerzo:** L

## Qué hace Harbiz

Tiene una agenda con:
- **tipos de sesión** con color (entrenamiento personal, yoga, nutrición,
  fisioterapia…);
- **horarios de citas**: franjas en las que el cliente reserva desde la app,
  presenciales u online, con duración;
- **sesiones agendadas** y su actividad;
- reglas de reserva (cuánto antes se puede reservar o cancelar, si se ven los
  asistentes), **recordatorio automático una hora antes**, emails al
  organizador al reservar o cancelar, y bonos que se canjean.

En la cuenta revisada la agenda **apenas se usaba** (los horarios estaban
caducados): este entrenador gestiona las citas por otros medios.

## Problema para el entrenador

Concertar, recordar y anotar las sesiones presenciales u online se hace por
WhatsApp y de memoria, fuera de la herramienta.

## Propuesta para Nutriforma

Fase 1, mínima:
- Tipos de sesión y **disponibilidad semanal** del entrenador.
- El cliente reserva o cancela en la app dentro de esas franjas, con límites
  de antelación.
- La cita aparece en el calendario del cliente y en una agenda del entrenador
  en el panel; recordatorio automático (aviso y email) antes de la cita.
- Exportar a calendarios externos (enlace iCal de solo lectura).

## Alcance

### Dentro
- Fase 1 de arriba.

### Fuera
- Clases con aforo, listas de espera y bonos (dependen de HZ-019 para cobrar).
- Videollamada integrada (se pega un enlace).

## Criterios de aceptación
- Dos clientes no pueden reservar la misma franja individual.
- El recordatorio llega una vez, a la hora configurada.

## Relación con el backlog
- Nuevo. Toca el calendario del cliente (NUTRI-053) y los avisos (NUTRI-059).
  Priorizar solo si hay demanda real: el entrenador de referencia no lo usa.
