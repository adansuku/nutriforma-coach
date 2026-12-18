# HZ-006: Resumen semanal de cada cliente generado con IA

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🔴 alto · **Esfuerzo:** M

## Qué hace Harbiz

Su asistente de IA, en un panel de chat, sugiere «generar un reporte para un
cliente» (métricas, adherencia, próximos pasos). Es **bajo demanda**: el
entrenador tiene que pedirlo cliente por cliente desde el chat.

## Problema para el entrenador

El seguimiento semanal (mirar qué entrenó cada uno, cómo fue el check-in,
cómo va el peso, escribirle algo) es lo que más tiempo se lleva con muchos
clientes, y se repite igual cada semana.

## Propuesta para Nutriforma

1. Al recibir el check-in semanal (o el domingo si no llega), un job prepara
   para cada cliente un **resumen en borrador** (`client_weekly_summaries`):
   - datos calculados por el backend (no por la IA): sesiones hechas y no
     hechas, RPE medio, comidas marcadas, peso y su tendencia, medidas, check-in
     y ajuste propuesto (NUTRI-061);
   - un texto corto de la IA con lo destacable y una **propuesta de mensaje**
     para el cliente.
2. En la bandeja de check-ins (NUTRI-061), cada fila enseña el resumen. El
   entrenador lo lee, edita el mensaje y lo envía con un clic por el chat
   (NUTRI-060), o lo descarta. **Nunca se envía solo.**
3. Lo que se manda al modelo no lleva el nombre ni el email del cliente (como
   en NUTRI-056), y pasa por `Ai::RedLines`.
4. Coste en `ai_usages` y cuota de la organización; se puede desactivar por
   organización.

## Alcance

### Dentro
- Job semanal, modelo de borrador, prompt con salida estructurada y
  validación, `Ai::FakeClient` en test y desarrollo.
- Integración en la bandeja de check-ins y en la ficha («Resumen de la semana»).
- Enviar el mensaje editado por el chat.

### Fuera
- Envío automático sin revisión.
- Resumen para el propio deportista en la app (posible después).

## Criterios de aceptación
- Con un check-in recibido, en menos de 1 minuto hay un resumen en borrador con
  cifras que cuadran con la ficha.
- El entrenador edita y envía el mensaje; queda en la conversación.
- Sin clave de Anthropic, el `FakeClient` genera un texto determinista y los
  tests pasan.

## Relación con el backlog
- Usa NUTRI-055/056 (adaptador de IA, cuota), NUTRI-060 (mensajes) y
  NUTRI-061 (revisión del check-in). Alimenta HZ-005.
