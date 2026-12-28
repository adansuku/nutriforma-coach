# Backoffice propio en ERB, no Avo

## Contexto
La documentación de stack describía el admin con Avo, pero el panel real es
`Backoffice::` (controladores + vistas ERB + Tailwind) desde NUTRI-006. NUTRI-020
lo rediseña y asume ERB explícitamente.

## Decisión
Mantener el panel propio en ERB + Tailwind y corregir la documentación.

## Alternativas
- **Avo**: CRUD rápido, pero añade una gema con su propio DSL y un sistema visual
  a medida; el panel es pequeño (catálogos, usuarios, revisión IA) y ya existe.
- **ActiveAdmin/Administrate**: mismo coste de adopción sin ventaja clara.

## Consecuencias
- La documentación de stack deja de mentir sobre Avo.
- Cualquier CRUD nuevo se escribe a mano con los tokens del panel.
- Si el panel crece (MVP 4, panel del entrenador), revisar la decisión.
