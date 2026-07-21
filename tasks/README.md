# Backlog — tickets para nova-spec

Cada fichero de esta carpeta es un **ticket** listo para arrancar con
`/nova-start <TICKET-ID>`. `novaspec/config.yml` tiene `ticket_system: none`,
así que los IDs los definimos aquí (no hay Jira detrás).

## Cómo usarlo

```bash
/nova-start NUTRI-002        # crea la rama y arranca el flujo
/nova-spec                   # redacta la spec (usa este fichero como entrada)
/nova-plan                   # genera tasks.md
/nova-build                  # implementa
/nova-review → /nova-wrap    # revisa, commitea y PR
```

El fichero de `tasks/` es la **entrada** (el "ticket de Jira" que no tenemos);
la spec de verdad la genera `/nova-spec` en `context/changes/active/<ID>/`.
Al cerrar un ticket, marcarlo abajo como hecho — no borrar el fichero.

## Convención de IDs

`NUTRI-NNN`, correlativos. Rama: `<type>/NUTRI-NNN-<slug>` con los tipos de
`novaspec/config.yml` (feature, fix, bugfix, hotfix, docs, refactor, chore, arch).

## Estado

| ID | Título | Área | Prioridad | Estado |
|---|---|---|---|---|
| NUTRI-001 | Onboarding / formulario inicial | mobile | — | 🚧 en curso |
| NUTRI-002 | Regla R11: lesión/molestia nueva | backend | 🔴 alta | 📋 pendiente |
| NUTRI-003 | Infra de tests + CI en mobile | mobile | 🔴 alta | 📋 pendiente |
| NUTRI-004 | API base URL configurable (dispositivo real) | mobile | 🔴 alta | 📋 pendiente |
| NUTRI-005 | Políticas Pundit reales | backend | 🟠 media | 📋 pendiente |
| NUTRI-006 | Lesiones en la app móvil | mobile | 🟠 media | 📋 pendiente |
| NUTRI-007 | Seed del catálogo (alimentos, recetas, ejercicios) | backend | 🟠 media | 📋 pendiente |
| NUTRI-008 | Check-in semanal en la app móvil | mobile | 🟠 media | 📋 pendiente |
| NUTRI-009 | Progreso y medidas en la app móvil | mobile | 🟠 media | 📋 pendiente |
| NUTRI-010 | Suscripciones con Stripe | backend | 🟡 baja | 📋 pendiente |
| NUTRI-011 | PDF de planes + jobs Sidekiq | backend | 🟡 baja | 📋 pendiente |
| NUTRI-012 | Objetivo con fecha: modelo de datos | arch | 🟠 media | 📋 pendiente |
| NUTRI-013 | Objetivo con fecha: fases y viabilidad | backend | 🟠 media | 📋 pendiente |
| NUTRI-014 | Manual interno en el admin | backend | 🟡 baja | 📋 pendiente |
| NUTRI-015 | Despliegue con Kamal (staging) | chore | 🟡 baja | 📋 pendiente |

## Antes de tocar `mobile/`

`mobile/AGENTS.md` es tajante: **leer https://docs.expo.dev/versions/v57.0.0/
antes de escribir código**. Expo SDK 57 + RN 0.86 + React 19.2 son versiones
recientes; la API ha cambiado y las recetas de memoria o de blogs suelen estar
desactualizadas. Aplica a NUTRI-003, 004, 006, 008 y 009.

## Nota sobre `docs/09-implementacion/plan-arranque.md`

Ese roadmap está **desactualizado respecto al código**: las fases 0–3 están en
su mayoría implementadas y el motor de reglas (fase 4) existe con specs, cosa
que el documento aún da por pendiente. Este backlog parte del estado real del
repo, no del roadmap. Conviene actualizar el roadmap en algún momento.
