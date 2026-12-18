# HZ-019: Cobros del entrenador a sus clientes y baja automática

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad + automatización
- **Valor:** 🟠 medio · **Esfuerzo:** L

## Qué hace Harbiz

Tiene un módulo de pagos propio, para que el profesional cobre a sus clientes:
- productos de pago único, **planes de suscripción** con renovación automática,
  y cupones;
- estado del plan de pago y del último pago en la lista de clientes (activo,
  pendiente de inicio, enviado, finaliza pronto, finalizado, disputa), y filtros
  por esos estados;
- comprobantes, facturación manual (cobrado y pendiente) y transferencias;
- **archivar al cliente automáticamente** cuando termina su suscripción;
- un plan de pago se puede elegir al invitar al cliente;
- un panel de negocio (ingresos, captación y retención), de pago.

En la cuenta revisada no estaba activado: todos los clientes aparecen «sin plan
de pago». En el inicio se insiste en que deje de perseguir a los clientes para
que paguen.

## Problema para el entrenador

Cobrar cada mes, perseguir los pagos, y dar de baja o pausar a quien no paga
se hace a mano, fuera de la herramienta.

## Propuesta para Nutriforma

- **Stripe Connect** (cuenta del entrenador o de la organización): tarifas de la
  organización (mensual, trimestral, bono de N sesiones). Enlace de pago al
  invitar al cliente o desde su ficha. El pago lo hace el cliente en la página
  de Stripe, nunca en Nutriforma.
- Estado de pago por vínculo (al día, pendiente, impagado, cancelado) en la
  lista y en la ficha, con filtros.
- **Reglas** (HZ-003): impagado N días → avisar al entrenador o pausar el
  acceso al plan; suscripción terminada → archivar el vínculo (opcional).
- Webhooks de Stripe idempotentes; nunca se guardan datos de tarjeta.

## Alcance

### Dentro
- Diseño y adaptador con implementación falsa, para desarrollar sin cuenta de
  Stripe (regla de la factoría).

### Fuera
- Facturación fiscal completa (el entrenador usa su gestoría o Stripe
  Invoicing).
- Activarlo en producción: necesita la cuenta y las claves de Stripe
  (**aparcado**, como NUTRI-036 y NUTRI-062).

## Criterios de aceptación
- Con el proveedor falso, un cliente invitado con tarifa pasa a «al día» al
  simular el pago, y a «impagado» al simular el fallo de renovación.
- La regla «archivar al terminar» archiva el vínculo y avisa al entrenador.

## Relación con el backlog
- Depende de la decisión de Stripe (NUTRI-036, NUTRI-062, aparcados). Usa HZ-003.
