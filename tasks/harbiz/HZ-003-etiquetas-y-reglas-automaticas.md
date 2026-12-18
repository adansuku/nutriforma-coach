# HZ-003: Etiquetas de clientes y reglas automáticas

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🔴 alto · **Esfuerzo:** M

## Qué hace Harbiz

Los clientes llevan etiquetas libres y la lista se filtra por ellas. Una
etiqueta puede tener «automatizaciones» (enviar un mensaje, mandar
formularios, asignar un programa o un plan de dieta, limitar el chat), pero
**solo se disparan al crear el cliente**. En la cuenta revisada no se usaban:
había una sola etiqueta, sin automatizaciones y sin clientes.

## Problema para el entrenador

Todo lo que pasa después del alta (pasar a la fase siguiente, cambiar de
objetivo, entrar en pretemporada) vuelve a ser manual. Y como la regla solo
vale en el alta, no compensa configurarla.

## Propuesta para Nutriforma

1. **Etiquetas de cliente por organización** (`client_tags`,
   `coach_client_tags`): crear, poner y quitar desde la lista y la ficha (también
   a varios a la vez). Filtro por etiqueta en la lista de clientes, en el
   calendario y en «Aplicar a varios» (HZ-002).
2. **Reglas** sencillas, «cuando pasa X, haz Y», por organización
   (`automation_rules`):
   - **Disparadores:** cliente aceptó la invitación · se le puso la etiqueta T
     · su plan se acaba en N días (HZ-001) · check-in recibido · N días sin
     actividad.
   - **Acciones:** aplicar el bloque B (con vista previa automática: si hay
     bloqueo por alérgeno, no se aplica y avisa) · enviar un mensaje de
     plantilla (HZ-009) · asignar un cuestionario (HZ-007) · asignar un
     asistente · poner o quitar una etiqueta · avisar al entrenador.
3. Cada ejecución queda registrada (`automation_runs`: regla, cliente,
   resultado, operación del calendario creada) y se ve en la ficha del
   cliente («Hecho automáticamente: …»). Lo que escribe en el calendario se
   deshace como cualquier operación.
4. Reglas en **pausa** por defecto al crearlas, y una vista previa: «Afectaría
   a 4 clientes ahora».

## Alcance

### Dentro
- Etiquetas, filtros y asignación en lote.
- Motor de reglas con los disparadores y acciones de arriba, ejecutado por
  jobs (eventos + barrido diario), idempotente por (regla, cliente, evento).
- Registro y vista en la ficha.

### Fuera
- Editor visual de flujos con ramas o esperas encadenadas.
- Acciones de cobro (HZ-019).

## Criterios de aceptación
- Regla «al aceptar la invitación → aplicar "Semana de bienvenida" y enviar el
  mensaje de bienvenida»: un cliente nuevo lo recibe sin que nadie toque nada, y
  el entrenador lo ve en la ficha.
- Una regla nunca se ejecuta dos veces para el mismo evento.
- Un asistente no crea ni edita reglas (matriz de permisos: owner y coach).
- Specs del PORO de evaluación de reglas, de los jobs y de las policies.

## Relación con el backlog
- Se apoya en NUTRI-043/044 (organización y vínculo), NUTRI-048 (aplicar),
  NUTRI-059 (avisos) y NUTRI-060 (mensajes).
- Es la base de HZ-001 (modo automático), HZ-002 (segmentos), HZ-007 y HZ-009.
