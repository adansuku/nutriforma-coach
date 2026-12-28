# Enfoque de nutrición para la microbiota — MVP 1

**Versión 1.0 — propuesta acotada y segura**
Documento interno · producto + técnico-clínico

Añade a Nutriforma un enfoque de "nutrición para la microbiota" **acotado a dos vías con evidencia y coste casi nulo**, activando una versión ligera ya en el MVP 1. Todo lo clínico queda fuera de forma permanente.

## Resumen y recomendación

La evidencia de que **la dieta modula la microbiota** (fibra, fermentados, diversidad vegetal, polifenoles) es sólida. Lo que **NO** tiene respaldo es la personalización por tests comerciales de microbiota ni el diagnóstico/tratamiento de trastornos digestivos sin profesional.

**Recomendación:** preparar el modelo de datos ahora y activar en el **MVP 1** una versión ligera y segura: etiquetas en recetas + 3 métricas + señales digestivas en el check-in + reglas suaves + disclaimers. La personalización avanzada (tests, dietas terapéuticas) se descarta o se pospone a fases muy posteriores.

## Vía A — Enfoque dietético (etiquetas y métricas)

### Evidencia por pilar

| Pilar | Evidencia | Nota |
|---|---|---|
| **Alimentos fermentados** | **Sólida** | Aumentan diversidad microbiana y reducen marcadores inflamatorios (estudio FeFiFo, Stanford). La recomendación con mejor relación evidencia/simplicidad. |
| **Diversidad vegetal (~30 plantas/sem)** | **Sólida (asociación)** | American Gut Project: >30 tipos de plantas/sem ↔ mayor diversidad y SCFA. El "30" es guía de comunicación, no umbral clínico; beneficios graduales. |
| **Fibra 25–35 g/día** | **Moderada-sólida** | EFSA/OMS ≥25 g/día. El efecto depende del estado basal de la microbiota. Subir **gradualmente**. |
| **Polifenoles** | **Emergente** | "Prebióticos candidatos" (ISAPP). Frutos rojos, cacao, té verde, AOVE. Etiquetar, sin claims fuertes. |

> Fuentes: [FeFiFo (Stanford)](https://med.stanford.edu/nutrition/research/completed-studies/fefifo.html) · [American Gut / 30 plantas](https://microsetta.ucsd.edu/30-plants-per-week/) · [EFSA fibra](https://efsa.onlinelibrary.wiley.com/doi/10.2903/j.efsa.2010.1462) · [ISAPP prebióticos](https://isappscience.org/resource/episode-15-a-primer-on-prebiotics/).

### Etiquetas propuestas en `RECETA`

El campo `etiquetas` ya existe. Se añaden:

- `fermentado` — yogur, kéfir, chucrut, kimchi, miso, tempeh, kombucha (fermentados vivos).
- `alto_fibra` — ≥6 g fibra/ración.
- `prebiotico` — inulina/FOS/GOS/almidón resistente (cebolla, ajo, puerro, avena, legumbres, plátano poco maduro).
- `polifenoles` — frutos rojos, cacao ≥70 %, té verde, AOVE, frutos secos.
- `diversidad_vegetal` — aporta ≥N especies vegetales distintas.

Campos de apoyo en `RECETA` (ver `02-datos/esquema-bd.md`): `fibra_g` (float, g/ración) y `especies_vegetales` (array de vegetales distintos), para las métricas sin parsear etiquetas.

### Métricas derivadas (explicables y gamificables)

- **g fibra/día** (objetivo ~30 g, ramp-up gradual).
- **nº de plantas distintas/semana** (objetivo orientativo 30, celebrando progreso).
- **raciones de fermentados/semana**.

## Vía B — Seguimiento digestivo (check-in)

Señales autoinformadas como **bienestar (no diagnóstico)**, en el bloque opcional del check-in:

| Campo | Tipo | Justificación |
|---|---|---|
| `digest_hinchazon` | int 0–3 | Sensible al cambio de fibra/fermentados; modula el ramp-up. |
| `digest_transito` | int 1–7 (Bristol) | Escala clínicamente validada, autoinformable de forma fiable. |

Reemplazan al genérico `digestion` del esquema original.

### Reglas de ajuste (ver R10 en `05-reglas/motor-reglas.md`)

- Fibra baja + digestión aceptable → subir fibra **gradualmente** (+3–5 g/sem).
- Digestión baja sostenida (≥2–3 sem) → priorizar fermentados sobre más fibra + mensaje de posible consulta profesional.
- Hinchazón/gases altos tras subir fibra → pausar o revertir el incremento.
- Síntomas persistentes/severos → **derivar** ("consulta a tu médico o dietista-nutricionista"), nunca diagnosticar.

## Línea roja permanente (todas las fases)

La app **NO** debe:
- Diagnosticar SIBO ni SII.
- Prescribir o guiar una dieta low-FODMAP autoadministrada (es intervención dirigida por dietista; riesgo de déficits y de conducta alimentaria desordenada).
- Interpretar tests de microbiota individuales (validez discutida).
- Prometer tratar o curar patologías.

**Disclaimer visible:** *"Nutriforma es una herramienta de bienestar y educación nutricional. No diagnostica, previene ni trata enfermedades, no es un dispositivo médico y no sustituye la consulta con tu médico o dietista-nutricionista. No apta para personas con trastornos de la conducta alimentaria. Si tienes síntomas digestivos persistentes o una condición de salud, consulta a un profesional."*

> Referencia de posicionamiento: ZOE se declara herramienta de bienestar, "no diagnostica ni trata enfermedades", y excluye a personas con trastornos de conducta alimentaria. Cara Care sí hace low-FODMAP pero **con dietista humano en el bucle** — precisamente porque es terreno clínico.

## Contexto de mercado

Demanda real y creciente (búsquedas "gut health" +35 %, "microbiome" +31 % en 2024; mercado de nutrición basada en microbioma en fuerte crecimiento). El segmento premium (ZOE ~£120/año + test ~£149; Viome ~$200–300 + suplementos) es caro y de validez discutida. **Nutriforma se diferencia por debajo:** nutrición pro-microbiota basada en evidencia poblacional, sin test, integrada en un plan que ya pagas. Honesto, barato y esquiva el flanco débil de los competidores.

## Fases

- **MVP 1 (activar):** 5 etiquetas + `fibra_g`/`especies_vegetales` + 3 métricas + 2 campos de check-in + reglas suaves + disclaimers. Marketing: "come para tu microbiota — 30 plantas, fermentados, +fibra".
- **MVP 2 (preparar):** módulo más rico (retos de diversidad, contenido educativo), aún sin tests.
- **MVP 3 (evaluar):** personalización adaptativa usando el histórico de `CHECKIN` (señales digestivas), dentro de reglas validadas. **Tests de microbiota: descartar** salvo evidencia futura mucho más sólida.
