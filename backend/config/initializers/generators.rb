# frozen_string_literal: true

# El esquema de Nutriforma usa UUID como clave primaria en todas las
# entidades (ver docs/02-datos/esquema-bd.md). Configuramos los generadores
# para que las nuevas tablas usen UUID por defecto.
Rails.application.config.generators do |g|
  g.orm :active_record, primary_key_type: :uuid
end
