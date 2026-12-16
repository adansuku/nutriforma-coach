# NUTRI-070: Subir el backend a Ruby 3.4 antes del fin de soporte de 3.3

- **Área:** backend+infra · **Tipo de rama:** `chore`
- **Prioridad:** 🟠 media (fecha límite: 2027-03-31) · **Depende de:** —

## Problema

NUTRI-068 dejó el backend en Ruby 3.3.14. La serie 3.3 deja de tener soporte el
**2027-03-31**; al acercarse esa fecha, el chequeo `EOLRuby` de Brakeman marcará
aviso y el CI del backend volverá a ponerse en rojo, bloqueando la factoría
como pasó con Rails 8.0.

## Alcance

### Dentro
- Ruby 3.4.x (último parche disponible en `ruby/setup-ruby` y Docker Hub) en
  `backend/.ruby-version`, `backend/Dockerfile`, `backend/Dockerfile.dev` y el
  ejemplo de `config/deploy.yml`. Reconstruir la imagen de desarrollo.
- Quitar el pin `connection_pool ~> 2.5` del Gemfile (existía solo por Ruby 3.3)
  si la suite pasa con 3.x.
- Revisar avisos de Ruby 3.4 (p. ej. `it`, literales de cadena congelados).

### Fuera
- Funcionalidad nueva.

## Criterios de aceptación
- «Lint & security» y «RSpec» en verde con todas las puertas intactas.
- `bin/dev up -d` arranca en :5002 con Ruby 3.4.
