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
Al cerrar un ticket (PR creado tras `/nova-wrap`): marcarlo como hecho en la
tabla de abajo **y** mover su fichero a `tasks/done/`. No borrar el fichero.

## Roadmap por fases (épicas)

El backlog de abajo es casi todo **MVP 1**. Las fases siguientes viven como
**épicas** en [`epics/`](epics/), no como tickets sueltos — para no llenar
`tasks/` de trabajo que depende de decisiones aún abiertas (socio experto,
proveedor de imágenes, histórico real de usuarios):

- [MVP1 — huecos pendientes](epics/mvp1-huecos.md) — accionable ya (dietas, alergias, fotos)
- [MVP2 — Hyrox + CrossFit](epics/mvp2-hyrox-crossfit.md) — amplía enums + metodología (experto)
- [MVP3 — IA](epics/mvp3-ia.md) — chat, catálogo generativo, imágenes, ajuste adaptativo

Cuando una fase se activa, sus candidatos se convierten en ficheros `NUTRI-NNN`
aquí y se arrancan con `/nova-start`.

## Convención de IDs

`NUTRI-NNN`, correlativos. Rama: `<type>/NUTRI-NNN-<slug>` con los tipos de
`novaspec/config.yml` (feature, fix, bugfix, hotfix, docs, refactor, chore, arch).

## Estado

| ID | Título | Área | Prioridad | Estado |
|---|---|---|---|---|
| NUTRI-001 | Onboarding / formulario inicial | mobile | — | ✅ hecho (PR #1) |
| NUTRI-002 | Regla R11: lesión/molestia nueva | backend | 🔴 alta | ✅ hecho (PR #6) · [done/](done/NUTRI-002-regla-r11-lesion.md) |
| NUTRI-003 | Infra de tests + CI en mobile | mobile | 🔴 alta | ✅ hecho (PR #3) · [done/](done/NUTRI-003-tests-ci-mobile.md) |
| NUTRI-004 | API base URL configurable (dispositivo real) | mobile | 🔴 alta | ✅ hecho (PR #2) · [done/](done/NUTRI-004-api-base-url.md) |
| NUTRI-005 | Políticas Pundit reales | backend | 🟠 media | ✅ hecho (PR #7) · [done/](done/NUTRI-005-politicas-pundit.md) |
| NUTRI-006 | Lesiones en la app móvil | mobile | 🟠 media | ✅ hecho (PR #9) · [done/](done/NUTRI-006-lesiones-mobile.md) |
| NUTRI-007 | Seed del catálogo (alimentos, recetas, ejercicios) | backend | 🔴 alta | ✅ hecho (PR #4) · [done/](done/NUTRI-007-seed-catalogo.md) |
| NUTRI-008 | Check-in semanal en la app móvil | mobile | 🟠 media | ✅ hecho (PR #5) · [done/](done/NUTRI-008-checkin-mobile.md) |
| NUTRI-009 | Progreso y medidas en la app móvil | mobile | 🟠 media | ✅ hecho (PR #8) · [done/](done/NUTRI-009-progreso-medidas-mobile.md) |
| NUTRI-010 | Suscripciones con Stripe | backend | 🟡 baja | 📋 pendiente |
| NUTRI-011 | PDF de planes + jobs Sidekiq | backend | 🟡 baja | 📋 pendiente |
| NUTRI-012 | Objetivo con fecha: modelo de datos | arch | 🟠 media | ✅ hecho (PR #11) · [done/](done/NUTRI-012-objetivo-fecha-datos.md) |
| NUTRI-013 | Objetivo con fecha: fases y viabilidad | backend | 🟠 media | 📋 pendiente |
| NUTRI-014 | Manual interno en el admin | backend | 🟡 baja | 📋 pendiente |
| NUTRI-015 | Despliegue con Kamal (staging) | chore | 🟡 baja | 📋 pendiente |
| NUTRI-016 | GDPR: borrar cuenta, exportar, consentimiento | backend+mobile | 🔴 alta | 📋 pendiente |
| NUTRI-017 | Disclaimers médicos y legales en la app | mobile | 🔴 alta | 📋 pendiente |
| NUTRI-018 | Recuperación de contraseña | backend+mobile | 🔴 alta | 📋 pendiente |
| NUTRI-019 | Sustituir comida/ejercicio desde la app | mobile | 🟠 media | ✅ hecho (PR #10) · [done/](done/NUTRI-019-sustituciones-mobile.md) |
| NUTRI-020 | Push: recordatorio de check-in | mobile+backend | 🟠 media | 📋 pendiente |
| NUTRI-021 | Build y publicación en stores (EAS) | mobile/infra | 🟡 baja-media | 📋 pendiente |
| NUTRI-022 | Perfil: aversiones alimentarias en texto libre | backend+mobile | 🟡 baja | 📋 pendiente |
| NUTRI-023 | Perfil: objetivo secundario / prueba física específica | backend+mobile | 🟡 baja | 📋 pendiente |
| **Rediseño claro — refactor visual** | | | | |
| NUTRI-024 | Sistema de diseño claro en la app (tokens + componentes) | mobile | 🔴 alta | 📋 pendiente |
| NUTRI-025 | Rediseño de bienvenida, login y onboarding | mobile | 🟠 media | 📋 pendiente |
| NUTRI-026 | Pantalla "Hoy" (sustituye a Plan) | mobile | 🔴 alta | 📋 pendiente |
| NUTRI-027 | Detalle de entreno y comida del día (rediseño + cambio) | mobile | 🟠 media | 📋 pendiente |
| NUTRI-028 | Check-in paso a paso y resultado del ajuste | mobile | 🟠 media | 📋 pendiente |
| NUTRI-029 | Rediseño de Progreso y Perfil | mobile | 🟡 baja-media | 📋 pendiente |
| NUTRI-030 | Rediseño visual del backoffice (+ buscador) | backend | 🟠 media | 📋 pendiente |
| **Rediseño claro — funcionalidades que pide el diseño** | | | | |
| NUTRI-031 | Plan por fecha: "hoy" real, selector de días, horario de comidas | backend+mobile | 🔴 alta | 📋 pendiente |
| NUTRI-032 | Marcar como hecho (entreno, ejercicios, comidas) + kcal consumidas | backend+mobile | 🟠 media | 📋 pendiente |
| NUTRI-033 | Racha y cumplimiento en Progreso | backend+mobile | 🟡 baja-media | 📋 pendiente |
| NUTRI-034 | Detalle de receta y de ejercicio en la app | mobile | 🟠 media | 📋 pendiente |
| NUTRI-035 | Imágenes del catálogo (recetas y ejercicios) | backend | 🔴 alta | 📋 pendiente |
| NUTRI-036 | Usuario y datos de demo listos para enseñar | backend | 🔴 alta | 📋 pendiente |
| NUTRI-037 | Objetivo con fecha en la app | mobile | 🟠 media | 📋 pendiente |
| NUTRI-038 | Avisos dentro de la app | backend+mobile | 🟡 baja-media | 📋 pendiente |
| **Demo funcional — huecos de producto** | | | | |
| NUTRI-039 | Cerrar el bucle semanal: aplicar el ajuste y generar la semana siguiente | backend+mobile | 🔴 crítica | 📋 pendiente |
| NUTRI-040 | Demo accesible para clientes (web/instalable + staging) | mobile+infra | 🔴 alta | 📋 pendiente |
| NUTRI-041 | Ampliar el catálogo para que los planes tengan variedad | backend | 🟠 media-alta | 📋 pendiente |
| NUTRI-042 | Respetar dieta y alergias en el generador | backend | 🔴 alta | 📋 pendiente |

## Orden de ejecución recomendado

Revisión 2026-10-25 (decisión de producto): **primero una demo funcional y
vendible** — rediseño claro + todo lo que el diseño promete funcionando de
verdad. Pagos y legal esperan a después de la demo (no se lanza a público sin
ellos). Diseño de referencia y tokens en
`docs/08-diseno/diseno-y-ux.md §Sistema visual claro` (incluye el enlace al canvas).

**Hechos:** ~~NUTRI-004~~ · ~~003~~ · ~~007~~ · ~~008~~ · ~~002~~ · ~~005~~ · ~~009~~ · ~~006~~ · ~~019~~ · ~~012~~ (PRs #2-#11).

### Fase A — Demo funcional y vendible
(`‖` = puede ir en paralelo)

1. **NUTRI-039** — cerrar el bucle semanal (el ajuste del check-in hoy no se aplica). **← siguiente.** ‖ **NUTRI-024** — sistema de diseño en la app.
2. **NUTRI-042** — dieta y alergias en el generador. ‖ **NUTRI-035** — imágenes del catálogo → **NUTRI-041** — ampliar catálogo.
3. **NUTRI-031** — día real del plan + horario de comidas. ‖ **NUTRI-030** — backoffice.
4. **NUTRI-026** — pantalla Hoy → **NUTRI-027** — entreno y comida del día.
5. **NUTRI-032** — marcar como hecho → **NUTRI-033** — racha y cumplimiento.
6. **NUTRI-028** — check-in paso a paso. ‖ **NUTRI-034** — detalle de receta/ejercicio.
7. **NUTRI-013** (backend) → **NUTRI-037** — objetivo en la app → **NUTRI-029** — progreso y perfil.
8. **NUTRI-025** — bienvenida y onboarding. ‖ **NUTRI-038** — avisos en la app.
9. **NUTRI-036** — datos de demo (versión parcial posible tras 035/041).
10. **NUTRI-015** — staging con Kamal → **NUTRI-040** — demo accesible por enlace.

### Fase B — Lanzamiento público (después de vender la demo)
11. Legal y cuenta: **NUTRI-018** (recuperar contraseña) → **NUTRI-016** (GDPR) → **NUTRI-017** (disclaimers).
12. Cobro y stores: **NUTRI-010** (Stripe) → **NUTRI-021** (stores).
13. Mejora continua: NUTRI-020 (push), 011 (PDF/jobs), 014 (manual admin), 022, 023 (perfil).

### Ajustes de dependencia (revisión)
- **NUTRI-002 (R11) ya implementada.** Lee `Injury` del perfil, no
  `Checkin.discomfort` (sigue sin uso — mapa zona→muscle_group provisional en
  `Rules::InjuryZoneMap`, pendiente de validación del experto). **NUTRI-006
  (lesiones en la app) ya implementada** — alimenta ese filtro de seguridad
  real desde un selector cerrado de zona (ver
  `context/decisions/injury-area-closed-selector.md`), no solo un CRUD sin
  efecto.
- **NUTRI-012 ya implementada (PR #11)** — `Goal`/`Phase` como tablas
  separadas, ver `context/decisions/goal-phase-separate-tables.md`.
  **NUTRI-013 queda desbloqueada**: puede arrancar sobre ese modelo de datos.

## Ruta crítica al MVP (lanzar cuanto antes)

> Desde 2026-10-25 esta ruta es la **Fase B** del orden de arriba: se aborda
> después de la demo funcional (Fase A). Sigue siendo imprescindible para lanzar.

Objetivo: sacar el MVP lo antes posible **sin riesgo legal**. Lo imprescindible
para poder lanzar, en orden:

**Funciona de punta a punta:**
1. ~~NUTRI-004~~ · ~~NUTRI-003~~ · ~~NUTRI-007~~ · ~~NUTRI-008~~ · ~~NUTRI-009~~ · ~~NUTRI-006~~ · ~~NUTRI-019~~ (hechos)

**No se puede lanzar sin esto (legal/cuenta):**
4. NUTRI-018 (recuperar contraseña) · 5. NUTRI-016 (GDPR: borrar/exportar/consentimiento) · 6. NUTRI-017 (disclaimers)

**Salir a producción y stores:**
7. NUTRI-015 (Kamal/producción) · 8. NUTRI-021 (build + stores) · 9. NUTRI-010 (Stripe, para cobrar)

**Después del lanzamiento (mejora continua):**
011 (PDF/jobs), 020 (push), 014 (manual), 012→013 (metas con fecha), 022→023 (perfil: aversiones/objetivo secundario, referencia en `motor-reglas.md §4.5`).

> Nota: R11 (NUTRI-002) ya está implementada (PR #6) — el motor excluye
> ejercicios de la zona lesionada con máxima prioridad, sobre un mapa
> zona→muscle_group provisional pendiente de validación del experto. NUTRI-006
> (declarar lesiones desde la app, PR #9) ya está implementada — un usuario
> real puede alimentar esta regla sin pasar por el admin.
>
> Nota: Pundit (NUTRI-005) ya implementada (PR #7) — autorización real en API
> y admin, manteniendo 404 en accesos cross-user (ver
> `context/decisions/pundit-scope-first-then-authorize.md`). Solo
> `Backoffice::UsersController#subscription` está restringida a superadmin.

## Antes de tocar `mobile/`

`mobile/AGENTS.md` es tajante: **leer https://docs.expo.dev/versions/v57.0.0/
antes de escribir código**. Expo SDK 57 + RN 0.86 + React 19.2 son versiones
recientes; la API ha cambiado y las recetas de memoria o de blogs suelen estar
desactualizadas. Aplica a cualquier ticket de `mobile/` (pendientes: 016-018,
020-029, 031-034, 037-040).

## Nota sobre `docs/09-implementacion/plan-arranque.md`

Ese roadmap está **desactualizado respecto al código**: las fases 0–3 están en
su mayoría implementadas y el motor de reglas (fase 4) existe con specs, cosa
que el documento aún da por pendiente. Este backlog parte del estado real del
repo, no del roadmap. Conviene actualizar el roadmap en algún momento.
