# NUTRI-006: Lesiones en la app móvil

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media

## Problema

El backend ya expone lesiones: `POST|GET|DELETE /v1/profiles/injuries`
(`V1::InjuriesController`, modelo `Injury`). La app **no las usa**: NUTRI-001
las dejó explícitamente fuera de alcance ("Lesiones (`INJURY`) — ticket aparte").

Sin declarar lesiones, el generador de planes no puede excluir ejercicios
contraindicados — que es justo lo que las hace valiosas.

## Objetivo

Que el usuario pueda declarar y gestionar sus lesiones desde la app, y que eso
afecte a los planes generados.

## Alcance

### Dentro
- `mobile/src/api/injuries.ts`: tipo `Injury` + `listInjuries()`,
  `createInjury()`, `deleteInjury()` (derivar campos del contrato de API).
- Paso opcional de lesiones en el wizard de onboarding (reutilizar el de NUTRI-001).
- Gestión desde la pestaña Perfil: listar, añadir, eliminar.
- Regenerar plan tras cambiar lesiones (o avisar de que se aplicará en el siguiente).
- Tests (NUTRI-003 debería ir antes).

### Fuera
- Lógica de exclusión por lesión en el motor — eso es backend y se solapa con
  NUTRI-002 (R11). Coordinar: R11 es la molestia *nueva* del check-in;
  `INJURY` es la lesión *preexistente* del perfil.

## Criterios de aceptación
- Se puede añadir y eliminar una lesión desde Perfil, persistida en backend.
- El wizard permite declararlas en el alta sin ser obligatorio.
- El plan generado tras declarar una lesión no incluye ejercicios de esa zona.

## Referencias
- `app/controllers/v1/injuries_controller.rb` · `docs/03-api/contrato-api.md`
