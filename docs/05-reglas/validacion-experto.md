# Decisiones pendientes del socio experto — baseline vigente

**Versión 1.0 — 2026-10-25.** `motor-reglas.md §5` deja una lista de preguntas
abiertas «para el socio experto». Ninguna bloquea el desarrollo: este documento
fija el **baseline que el código implementa hoy** y separa lo que es copy de lo
que es lógica, para que la validación del experto cambie textos o números sin
reescribir pantallas.

Regla general: lo que ya está implementado y cubierto por specs (magnitudes de
ajuste, umbrales de R1–R11, fórmulas de macros) es la fuente de verdad mientras
el experto no diga lo contrario. Este documento **no** los reabre.

## 1. Semántica de las escalas 1–5

Decisión: las escalas del check-in son **ordinales ascendentes** (1 = mínimo,
5 = máximo del constructo). La lógica compara ordinales y umbrales; nunca
interpreta el significado clínico de un nivel concreto.

- Energía, hambre, sueño, adherencia y RPE usan 1–5.
- Las etiquetas visibles son **copy provisional** y cada escala responde a su
  pregunta (energía `Muy baja … Muy alta`, adherencia `Nada … Del todo`, sueño
  `Muy mal … Muy bien`). Los textos están en `mobile/src/i18n/es.ts`
  (`checkin.*`); `mobile/src/features/checkin/scale-labels.ts` los asocia a los
  valores.
- El experto puede reescribir las cinco etiquetas de una escala cambiando solo
  los textos de `es.ts`. Los valores que se envían a la API no cambian.
- Prohibido en UI: mostrar el número pelado. Siempre texto + barras de nivel.

Señales digestivas (escala propia, no 1–5):
- Hinchazón 0–3 (`Nada/Leve/Moderada/Intensa`).
- Tránsito 1–7 (Bristol simplificado).
- El disparador del aviso clínico vive en `mobile/src/features/checkin/
  clinical.ts` y es la **única** fuente de esa condición. No se replica en
  pantallas ni en el backend.

Pendiente real del experto: el *significado* de cada nivel (por ejemplo, qué es
«energía 2»). Cambiarlo es cambiar copy, no lógica.

## 2. «Día cumplido» y racha (NUTRI-025)

Regla provisional, implementable y testeable:

- **Día planificado**: día de la semana con sesión de entreno en el plan, o día
  de descanso planificado.
- **Día cumplido**:
  - día con entreno → la sesión está marcada como hecha (NUTRI-024), o
  - día de descanso → al menos **2 comidas** marcadas como hechas.
- **Racha actual**: número de días consecutivos cumplidos. Se cuenta hasta hoy
  si hoy ya se cumplió, o hasta ayer si el día de hoy todavía está en curso. Un
  día planificado sin cumplir la rompe y la reinicia a 0.
- **Cumplimiento semanal**: días cumplidos / días planificados de la semana en
  curso, en porcentaje entero. El descanso cuenta como día planificado.
- **Entrenos hechos**: sesiones completadas en la ventana seleccionada (4, 8 o
  12 semanas).
- Sin datos suficientes → el bloque **no se pinta**. Nunca un 0 inventado.

El cálculo va en un PORO de dominio (sin Rails), con specs para: semana a
medias, día de descanso, cambio de plan a mitad de semana y racha que empieza
hoy.

## 3. Aversiones en texto libre (NUTRI-041)

Decisión: **se capturan, no se usan**.

- Campo libre, opcional, máximo 10 entradas de 80 caracteres.
- Deduplicación sin distinguir mayúsculas ni tildes.
- Visible en el backoffice junto al perfil, para que quien ajuste el plan a mano
  tenga contexto.
- **No** modifica el generador ni el motor de reglas. Usarlas para filtrar
  recetas/alimentos exige una decisión aparte (implica matching semántico y
  riesgo de falsos positivos).

## 4. Objetivo secundario (NUTRI-042)

Decisión: **se captura, no se usa**.

- Un campo de texto opcional, máximo 120 caracteres (`secondary_goal`).
- Visible en el backoffice; el plan se sigue rigiendo por el objetivo principal.
- Modelarlo como un tipo de meta (con fecha, fases, reglas) es una decisión de
  producto posterior, no parte de este campo.

## 5. Lo que sigue abierto de verdad

| Pregunta de `motor-reglas.md §5` | Estado |
|---|---|
| Corte de adherencia, ±5–10 %, ventana de confirmación, diet break 8/12 | **Implementado**; el experto valida sobre producto en uso |
| Semántica de las escalas 1–5 | **Cerrada aquí** (ordinal + copy) |
| Baremos por deporte/objetivo | Fuera del MVP 1; no bloquea |
| Gamificación (logros, medallas) | Fuera de alcance (NUTRI-025 lo excluye) |

## Consecuencia para el backlog

NUTRI-016, 021 (parte no experta), 025, 041 y 042 quedan **desbloqueados**.
La validación del experto se convierte en una revisión de copy y umbrales sobre
una app funcionando, no en un prerrequisito.
