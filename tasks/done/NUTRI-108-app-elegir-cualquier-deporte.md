# NUTRI-108: App — el deportista elige cualquier deporte configurado

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

El formulario inicial y la edición del perfil de la app solo ofrecen **Trail, Asfalto y
Fuerza** (lista fija en `mobile/src/features/onboarding/wizard.tsx`). Pero el producto es
para entrenadores de **cualquier deporte**, y NUTRI-049 ya hizo los deportes
configurables (boxeo, pádel…). Un cliente de un entrenador de boxeo o de pádel no puede
indicar su deporte, y el perfil no refleja lo que de verdad entrena.

## Alcance

### Dentro
- La app pide la lista de deportes a la API (`sports`, NUTRI-049) en lugar de tener una
  lista fija, con su nombre traducido y su icono si lo hay. Así un deporte nuevo aparece
  sin publicar otra versión de la app.
- Con muchos deportes, una cuadrícula con búsqueda o con los más comunes primero.
- El perfil guarda el deporte elegido. Si el motor de generación automática no tiene
  reglas para ese deporte, el deportista sin entrenador recibe el plan genérico más
  cercano (*default* provisional anotado en `AUTOPILOT.md`), y el que tiene entrenador
  recibe el plan que le prepare su entrenador.
- Los perfiles existentes con `trail`, `road` o `strength` siguen funcionando, sin
  migraciones destructivas.
- Tests de Jest y RSpec.

### Fuera
- Reglas de entrenamiento específicas por deporte en el motor (otro ticket si hace falta).

## Criterios de aceptación
- En el formulario inicial y al editar el perfil se puede elegir boxeo o pádel, y se guarda.
- Un deporte creado por el staff aparece en la app sin cambiar su código.
- Tests en verde, textos vía i18n (`es`).
