# NUTRI-107: App — la sesión de carrera dice qué hay que hacer

## Story
As un corredor amateur, I want ver calentamiento, parte principal, vuelta a la calma e intensidad, so that sepa hacer la sesión de hoy.

## Goal
La pantalla de una carrera del motor deja de estar vacía.

## Context
El motor distingue `run` y `run_quality`, pero la app solo recibe tipo y minutos (QA 2026-12-17).

## Scope
### In scope
- `Rules::RunSessionGuide` (PORO): tipo + nivel + fase + minutos → estructura. Parámetros PROVISIONALES en `config/rules_engine.yml`, textos i18n es/en.
- `sessions[].guide` en los endpoints `/v1/training-plans`.
- App: detalle con la estructura, fichas solo con dato, duración una vez; Hoy con el nombre de la sesión como título.
### Out of scope
- Sesiones del entrenador (NUTRI-054), ritmos personalizados, fuerza, vista del entrenador en `/admin`.

## Closed decisions
- La guía se calcula al leer (sin columna ni migración): vale también para planes ya generados.
- Solo para sesiones `origin: engine`, tipo `run`/`run_quality`, sin ejercicios; en otro caso `guide: null`.
- Nivel: el del perfil (sin nivel → principiante). Fase: la del objetivo activo que cubre la fecha de la sesión; sin fase → plantilla `default`.
- Carrera suave: continua en Z2. Calidad: tempo en base, series en build/peak/taper/sin fase.
- Contrato: `guide = { kind, provisional, summary, intensity: {label, zone, rpe_min, rpe_max, description}, blocks: [{key: warmup|main|cooldown, title, minutes, description}] }`.

## Expected behavior
- Normal: los tres bloques suman `duration_minutes`.
- Edge cases: sesión sin minutos → `guide: null`; sesión muy corta → bloques proporcionales, nunca negativos.
- Failure: sin guía ni notas ni ejercicios → «Sesión continua, sin ejercicios pautados».

## Expected output
Campo nuevo en la API y pantalla rellena.

## Success criteria
- Los del ticket `tasks/NUTRI-107-app-sesion-carrera-sin-contenido.md`.

## Architectural impact
- Affected services: backend, mobile
- Referenced decisions: clinical-logic-single-source-of-truth, plan-calendar-in-backend-tz-header
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Generar plan de un corredor, abrir Hoy → Empezar entreno.

### What to check
- API/UI: `guide` presente en carreras, ausente en fuerza; ninguna ficha «—».

## Risks
- Valores sin validar por el experto: marcados provisionales en `motor-reglas.md` §4 y §5.
