# NUTRI-042: Respetar dieta y alergias en el generador de nutrición

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (seguridad alimentaria + credibilidad en la demo)
- **Origen:** épica MVP1, candidatos C1 + C2

## Problema

`profiles.diet_prefs`, `profiles.allergies` y `recipes.allergens` existen, pero
el generador de nutrición no los usa (verificado: ningún servicio ni clase del
dominio los lee). Un cliente que se registra como vegetariano o alérgico al
marisco en la demo puede recibir salmón: pierde la confianza al instante, y con
alergias es además un riesgo real.

## Objetivo

Que el plan nunca incluya recetas con alérgenos declarados y respete la dieta
elegida (vegetariana, vegana, sin gluten, sin lactosa).

## Alcance

### Dentro
- Alergias como **restricción dura** (nunca servir), dieta como filtro de
  catálogo; ambas aplicadas en el generador (POROs) y en las alternativas de
  "Cambiar" (`ApplySubstitution`).
- Si el catálogo filtrado no cubre un hueco, fallar de forma explícita (aviso)
  en vez de servir algo prohibido.
- Onboarding/perfil: asegurar que el usuario puede declarar dieta y alergias
  con opciones cerradas (coordina con NUTRI-025).
- Specs exhaustivas por alérgeno y por dieta, incluido el caso sin cobertura.

### Fuera
- Aversiones en texto libre (NUTRI-022).

## Criterios de aceptación
- Ningún plan ni alternativa contiene un alérgeno declarado por el usuario.
- Un usuario vegetariano no recibe carne ni pescado.

## Referencias
- `tasks/epics/mvp1-huecos.md` (C1, C2).
