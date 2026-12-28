# Matriz de permisos de la organización en un único PORO

**Date**: 2026-12-16

## Decision
Qué puede hacer cada rol dentro de una organización de entrenador (`owner`,
`coach`, `assistant`, y `athlete` para sus propios datos) vive en **un solo
sitio**: `Organizations::PermissionMatrix` (`backend/app/domain/organizations/`),
un PORO sin Rails ni BD. Es una tabla de acción × rol que devuelve el alcance
(`:all`, `:own`, `:assigned`, `:draft`, `:read_only` o `false`). Las policies de
Pundit (`OrganizationScopedPolicy` y sus hijas) solo resuelven el rol de
membresía del usuario y preguntan a la matriz con `can?(:accion)`. Una acción
desconocida lanza `UnknownAction` (un typo falla, no deniega en silencio); un
rol ausente (no miembro) recibe `false`.

Para cambiar un permiso se cambia **una celda de la matriz y su spec**, nunca
una policy. La matriz es el default provisional de
`docs/11-plataforma-entrenador/vision.md`, pendiente de validar con
entrenadores reales.

## Discarded alternative
Reglas repartidas dentro de cada policy de Pundit (`MembershipPolicy#update?`
→ `owner?`, `InvitationPolicy#create?` → `owner?`, y en tickets posteriores
`BlockPolicy`, `ClientPolicy`, etc. con sus propios `if role == ...`). Es el
patrón Pundit habitual y no necesita una clase más.

## Why
- La visión define los permisos como **una matriz** (9 acciones × 4 roles) y la
  marca como provisional: va a cambiar cuando hablen entrenadores reales. Con
  las reglas repartidas, cambiar «el asistente puede publicar» obliga a buscar
  en varias policies; con la matriz es una celda.
- Varios tickets (biblioteca, bloques, planes, IA, datos de clientes) reutilizan
  las mismas celdas. Repartidas, cada policy reinterpretaría «coach: solo lo
  suyo» a su manera.
- Se puede testear entera y aislada: cada celda tiene su spec unitario
  (`spec/domain/organizations/permission_matrix_spec.rb`), sin factorías ni BD.
- La matriz del código y la del documento de visión se comparan de un vistazo.

## Accepted cost
- Una indirección más: para saber si un `coach` puede actualizar algo hay que
  leer la policy **y** la matriz.
- La matriz solo dice el **alcance** (`:own`, `:assigned`…). Cada policy o scope
  sigue teniendo que aplicarlo (filtrar «sus clientes», «los asignados») cuando
  exista la relación entrenador↔cliente (`coach_clients`).
- Hay celdas que hoy no protegen ningún endpoint (biblioteca, planes, IA, datos
  de clientes): solo están cubiertas por el spec de la matriz hasta que llegan
  sus tickets.
- No sustituye al scope previo: los controladores siguen acotando primero a las
  organizaciones del usuario (no miembro → 404) y luego autorizan (miembro sin
  permiso → 403). Ver `pundit-scope-first-then-authorize.md`.
