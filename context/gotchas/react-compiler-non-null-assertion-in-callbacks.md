# React Compiler evalúa las dependencias de los callbacks en cada render

En la app (Expo SDK 57, React Compiler activo en el build), un callback como
`() => router.push({ params: { id: training!.id } })` no se ejecuta solo al
pulsar: el compilador lo memoiza y **lee `training.id` durante el render** para
comparar dependencias. Si `training` es `null`, la pantalla entera se cae con
`TypeError: Cannot read properties of null (reading 'id')`.

Caso real en NUTRI-111: Hoy de un cliente con entrenador y sin plan («Tu
entrenador prepara tu plan») dejó de pintarse. **Jest no lo detecta**: el
preset de tests no aplica el compilador, así que el test de ese estado pasaba.
Lo destapó la captura `cliente-hoy-entrenador` de `tools/screenshots/run.sh`.

Regla: dentro de callbacks de componentes, nada de `!` sobre datos que pueden
faltar. Leer el valor con `?.` fuera del callback (`const trainingId =
training?.id`) y comprobarlo dentro (`if (!trainingId) return`). Ver
`mobile/src/app/(app)/plan.tsx`.
