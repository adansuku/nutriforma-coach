# `getByText(regex)` de Playwright casa con el texto de una tarjeta entera

La máscara de emails privados de `tools/screenshots` (`mask: [page.getByText(PRIVATE_EMAIL_RE)]`)
tapaba la tarjeta del Perfil entera aunque el email fuera de demo
(`manual.cliente@nutriforma.dev`).

Con una expresión regular, `getByText` también evalúa el `textContent` de los
contenedores, y en React Native Web los textos hermanos se concatenan sin
espacios: la tarjeta da `Laura Martínmanual.cliente@nutriforma.devGratis`. Para
la regex el dominio era `nutriforma.devGratis`, que no es el de demo, así que lo
marcaba como privado.

Arreglo (NUTRI-044, `lib/privacy.mjs`): una mayúscula pegada al dominio de demo
no cuenta como parte del dominio (los emails se guardan en minúsculas). Hay un
test con ese caso en `test/privacy.test.mjs`.

Si una captura sale con un recuadro gris donde no hay ningún email real,
sospecha de esto: mira qué texto concatenado ve el contenedor.
