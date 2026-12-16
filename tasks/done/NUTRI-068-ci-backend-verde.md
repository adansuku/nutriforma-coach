# NUTRI-068: Volver a poner en verde el CI del backend

- **Área:** backend+infra · **Tipo de rama:** `chore`
- **Prioridad:** 🔴 crítica (bloquea todos los merges de la factoría) · **Depende de:** —

## Problema

El job «Backend CI» falla en `master` desde el 2026-10-25, en 3-4 segundos y
antes de ejecutar nada. Hay tres causas:

1. `ubuntu-latest` ahora es Ubuntu 26.04 y `ruby/setup-ruby` ya no tiene
   **Ruby 3.3.0**, que es el que fija `backend/.ruby-version`. Ese runner solo
   tiene el último parche de cada serie (3.3.14).
2. Cuando arranque, el job de seguridad fallará: **Brakeman** avisa de que
   **Rails 8.0 ya no tiene soporte**, y **bundle-audit** marca `crass 1.0.7` como
   vulnerable.
3. Ningún PR del backend puede pasar la puerta de merge de la factoría (visto en
   el PR #27, NUTRI-022).

## Objetivo

CI del backend en verde con todas las puertas intactas: RuboCop, Brakeman,
bundle-audit y RSpec.

## Alcance

### Dentro
- Subir Ruby al último parche 3.3.x disponible en el runner, de forma coherente en
  `backend/.ruby-version`, `backend/Dockerfile`, `backend/Dockerfile.dev` y
  `Gemfile.lock`. Reconstruir la imagen de desarrollo (`bin/dev build web`) y
  comprobar que `bin/dev up -d` sigue funcionando en el puerto 5002.
- Actualizar `crass` (y cualquier otra gema que marque bundle-audit) a una versión
  corregida.
- Rails sin soporte: actualizar a la versión de Rails con soporte que Brakeman deje
  de marcar (8.0 → 8.1), ejecutar `bin/rails app:update` con criterio y revisar los
  defaults nuevos. Revisar la gema `json` fijada en el Gemfile. Si la
  actualización rompe algo que no se pueda arreglar en este ticket, documentarlo y
  dejar el aviso concreto en `config/brakeman.ignore` con su justificación, sin
  desactivar Brakeman.
- No cambiar `runs-on` ni quitar pasos del workflow. Se permite fijar la versión
  del runner solo si Ruby no se puede subir.
- RSpec completo en verde en local y en CI.

### Fuera
- Funcionalidad nueva.

## Criterios de aceptación
- Los jobs «Lint & security» y «RSpec» pasan en el PR y en `master`.
- La pila de desarrollo arranca con la versión nueva de Ruby y de Rails.
