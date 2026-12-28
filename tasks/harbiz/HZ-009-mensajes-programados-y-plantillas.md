# HZ-009: Mensajes programados, plantillas y mensajes automáticos por evento

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** automatización
- **Valor:** 🟠 medio · **Esfuerzo:** M

## Qué hace Harbiz

- Se puede **programar un mensaje** para un cliente como tarea del
  calendario: un día, una hora y un texto (o una nota de voz), cliente a cliente.
- Hay un **mensaje de bienvenida** fijo que llega al chat del cliente en el alta.
- Los comentarios que deja el cliente al completar una actividad pueden llegar
  al chat del profesional.
- El inicio muestra cumpleaños de clientes como eventos.

## Problema para el entrenador

Los mensajes de siempre (ánimo el lunes, recordatorio del check-in,
felicitación por la racha, aviso del plan nuevo) se escriben a mano cada vez,
para cada cliente.

## Propuesta para Nutriforma

1. **Plantillas de mensaje** de la organización (`message_templates`) con
   variables (`{first_name}`, `{coach_name}`, `{streak}`, `{next_session}`…). Un
   botón «Plantillas» en el chat (NUTRI-060) las inserta.
2. **Programar** un mensaje para una fecha y hora, a un cliente o **a varios**
   (por selección, etiqueta o segmento: HZ-003, HZ-005). Un job los envía como
   mensajes normales de la conversación, con el entrenador como autor.
3. **Mensajes automáticos por evento**, cada uno activable por organización
   y con su plantilla: bienvenida al aceptar la invitación, plan nuevo
   aplicado, racha de N sesiones, cumpleaños (si el perfil tiene la fecha),
   check-in pendiente. Son reglas de HZ-003 con la acción «enviar mensaje».
4. En la conversación se distingue «Programado» o «Automático» para el
   entrenador; el cliente ve un mensaje normal.

## Alcance

### Dentro
- Plantillas con variables (sustitución en backend, nada sin rellenar).
- Programados a uno o a varios, cancelables mientras no se han enviado.
- Eventos de arriba, desactivados por defecto.

### Fuera
- Notas de voz y adjuntos subidos (depende del almacenamiento).
- Mensajes a grupos con conversación compartida (HZ-017).

## Criterios de aceptación
- Un mensaje programado para 12 clientes el lunes a las 8:00 llega a las 12
  conversaciones y cada uno ve su nombre.
- Un programado cancelado no se envía.
- El asistente no programa mensajes (solo lee, como en NUTRI-060).

## Relación con el backlog
- Amplía NUTRI-060 (mensajes) y NUTRI-059 (avisos). Usa HZ-003 (reglas).
