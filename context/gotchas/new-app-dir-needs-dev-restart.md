# Una carpeta nueva bajo `app/` no se autocarga hasta reiniciar el servidor de dev

Zeitwerk fija las raíces de autocarga al arrancar. Si un cambio crea una
carpeta nueva (p. ej. `backend/app/helpers/`, que no existía), el contenedor
`web` ya levantado no la ve: las vistas fallan con
`undefined method 'value_label'` (500) aunque los specs pasen, porque el
proceso de test sí arranca de cero.

Síntoma típico: las capturas de `tools/screenshots/run.sh` caducan con
`locator.waitFor: Timeout` en las páginas que usan el código nuevo.

Fix: `bin/dev restart web` tras crear la carpeta (o al cambiar a una rama que
la trae). Visto en NUTRI-071.
