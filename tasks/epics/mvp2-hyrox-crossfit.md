# Épica MVP2 — Hyrox + CrossFit

- **Fase:** MVP 2 · **Estado:** 🔵 planificada
- **Bloqueada por:** metodología de entreno validada por el socio experto

## Qué es

`documento-maestro.md §12`: *"Añadir Hyrox y CrossFit + fuerza aplicada
específica — ampliar público y casos de uso."* El perfil principal del MVP 1 es
trail/asfalto/fuerza; MVP 2 abre los otros dos deportes que la visión ya nombra
(§6: *"trail, asfalto, Hyrox, CrossFit, fuerza"*).

## Principio clave (de `CLAUDE.md`)

> MVP 2 (Hyrox/CrossFit) **solo amplía valores de `deporte`/`tipo`**.

No es un rediseño: es ampliar enums + añadir la **metodología** de generación
para esos deportes en el motor de reglas. El modelo de datos no cambia. Si algún
ticket pide tablas nuevas para Hyrox, revisar — probablemente se está saliendo
del alcance.

## Candidatos a ticket

### C1 — Ampliar enums de deporte/tipo (backend, aditivo)
- Añadir Hyrox y CrossFit a `sport` y los `type` de sesión/ejercicio. Ampliar el
  catálogo (ejercicios específicos: sled, wall balls, box jumps, kettlebell…).
- Aditivo y reversible. Prioridad: base del resto. Sin dependencia de esquema.

### C2 — Metodología de generación Hyrox (motor de reglas)
- Estructura de sesión específica (estaciones Hyrox, compromiso running+fuerza).
- **Depende del socio experto**, igual que las fórmulas del MVP 1 — son POROs
  puros en `app/domain/rules/`, con defaults provisionales marcados como tales.

### C3 — Metodología de generación CrossFit (motor de reglas)
- WODs / estructura AMRAP-EMOM-etc., escalado por nivel. Mismo patrón que C2.
- **Depende del socio experto.**

### C4 — Fuerza aplicada específica por deporte
- §6 y §10: *"fuerza al servicio del objetivo"*. Fuerza orientada a Hyrox/CrossFit
  frente a la fuerza básica del MVP 1. Motor. Depende del experto.

### C5 — Catálogo Hyrox/CrossFit (seed + admin)
- Poblar ejercicios y, si aplica, recetas orientadas a estos deportes. Reutiliza
  el seed de NUTRI-007 y el admin existente. Puede solaparse con la IA generativa
  del MVP 3 (generar catálogo más rápido) — decidir si se hace a mano ahora o se
  espera a MVP 3.

## Orden interno sugerido
C1 (enums+catálogo base) → C2/C3/C4 en paralelo cuando el experto valide → C5.

## Riesgo / dependencia principal
El cuello de botella no es técnico: es **tener la metodología validada**. Sin
ella, C2-C4 se pueden andamiar con defaults, pero no cerrar. Igual que el motor
del MVP 1 (checklist §5 de `docs/05-reglas/motor-reglas.md`).
