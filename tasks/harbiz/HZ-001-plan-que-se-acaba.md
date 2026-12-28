# HZ-001: Aviso de «plan que se acaba» y continuación en un gesto

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🔴 alto · **Esfuerzo:** M

## Qué hace Harbiz

El inicio del profesional tiene un widget que lista a los clientes que llevan
X días **sin ninguna tarea programada**, ordenados por antigüedad (en la cuenta
revisada había varios clientes con 7 a 23 días sin nada en el calendario). Es
solo un recordatorio: para resolverlo hay que entrar en cada cliente, abrir su
calendario y volver a programar, entreno a entreno o con un programa.

## Problema para el entrenador

El plan de cada cliente caduca (normalmente a las 4 semanas) y el entrenador
solo se entera cuando el cliente ya está sin nada. Entonces tiene que preparar
el siguiente bloque a mano, cliente por cliente. Es el trabajo repetitivo más
frecuente de la cuenta revisada: casi todos los programas llevan el nombre de un
cliente y un número correlativo («Entreno 1», «Entreno 2»…).

## Propuesta para Nutriforma

1. **Detectar antes, no después.** Una query (`Calendar::PlanRunway` o similar)
   calcula para cada vínculo activo la **última fecha con plan** (entreno y
   dieta por separado). En Inicio sale una lista nueva, «Planes que se acaban»,
   con los clientes a los que les quedan ≤ 7 días (umbral por organización), y
   un aviso `plan_ending` al entrenador (NUTRI-059), que entra también en el
   resumen diario por email.
2. **Continuar en un gesto.** Desde la fila: «Continuar»:
   - **Repetir lo último**: reaplica el último bloque aplicado a partir del día
     siguiente al fin (vista previa `dry_run` como siempre).
   - **Siguiente bloque de la secuencia**: si el bloque aplicado pertenece a una
     secuencia (p. ej. «Fase 1 → Fase 2 → Fase 3», ver HZ-004), propone el
     siguiente.
   - **Borrador con IA**: abre NUTRI-056 con el cliente ya elegido y el brief
     relleno a partir del bloque anterior y de su adherencia (HZ-006).
3. **Modo automático opcional** por cliente: «Al acabar, continuar con…» deja
   programada la continuación. Un job diario la aplica N días antes del fin
   como operación del calendario (deshacible) y avisa al entrenador. Nunca
   pisa lo que el entrenador ya haya puesto en esas fechas.

## Alcance

### Dentro
- Query del fin del plan por vínculo, lista en Inicio, aviso `plan_ending`.
- Acciones «Repetir lo último» y «Abrir borrador con IA» desde la lista.
- Ajuste por organización del umbral de días (por defecto 7, provisional).
- Continuación automática opcional por cliente (columna aditiva en
  `coach_clients`, p. ej. `auto_continue_block_id`), con job diario.

### Fuera
- Secuencias de bloques (HZ-004): aquí solo se usa si ya existe.
- Clientes con `engine_plans: true` (el motor ya genera cada semana).

## Criterios de aceptación
- Un cliente con entreno hasta dentro de 5 días aparece en «Planes que se
  acaban» con la fecha exacta; uno con plan para 3 semanas, no.
- «Repetir lo último» pasa por la vista previa y deja una operación en el
  historial que se deshace.
- La continuación automática no escribe sobre fechas ocupadas y genera un aviso.
- Specs de la query, del job y de request del panel.

## Relación con el backlog
- Usa NUTRI-048/053 (aplicar, reaplicar, deshacer), NUTRI-059 (avisos y
  resumen diario) y NUTRI-056 (borrador con IA).
- Complementa la alerta «Cliente inactivo» de NUTRI-059: esa mira al cliente;
  esta mira al plan.
