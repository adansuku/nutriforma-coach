# HZ-011: Resumen diario del plan para el deportista

- **Área:** backend + mobile
- **Tipo:** automatización
- **Valor:** 🟠 medio · **Esfuerzo:** S

## Qué hace Harbiz

Tiene un ajuste para que el cliente reciba **cada mañana a una hora fija** una
notificación con lo que tiene ese día. También manda recordatorios de las
sesiones reservadas una hora antes.

## Problema para el entrenador

Si el cliente no abre la app, no entrena y el entrenador acaba escribiéndole
a mano para recordárselo (o lo ve tarde en el cumplimiento).

## Propuesta para Nutriforma

1. Un aviso diario al deportista con su día: sesiones (nombre y duración) y
   comidas o kcal objetivo, a la hora que elija (por defecto las 7:30, en su
   zona horaria). Solo si tiene algo ese día.
2. Canales: aviso dentro de la app (NUTRI-029) y email ya; push cuando
   NUTRI-038 tenga credenciales. Preferencia por canal en Ajustes de la app
   (NUTRI-059).
3. La organización puede desactivarlo o cambiar la hora por defecto para sus
   clientes.
4. El recordatorio del check-in semanal entra en el mismo mecanismo.

## Alcance

### Dentro
- Job por franjas horarias, idempotente por (usuario, día).
- Plantilla de email e i18n; aviso en la app.

### Fuera
- Push real (NUTRI-038, aparcado por credenciales).

## Criterios de aceptación
- Un cliente con sesión hoy recibe un único aviso a su hora; uno sin nada ese
  día, ninguno.
- Desactivar el email en sus preferencias lo para al día siguiente.

## Relación con el backlog
- Amplía NUTRI-029 y NUTRI-059; deja preparado NUTRI-038 (push).
