# Data.define sin defaults: factory method compartido en Base, no tocar cada subclase a ciegas

**Date**: 2026-07-26

## Decision
Cuando un tipo puro del motor (`Rules::Adjustment`, `Rules::CheckinContext`, u
otro `Data.define`) gana un campo nuevo que la mayoría de call sites no
necesita tocar, el default se centraliza en **un factory method en la clase
`Base` compartida** (ej. `CheckinRules::Base#build_adjustment`), no
repitiendo el valor por defecto en cada subclase que llama `Adjustment.new`.

## Discarded alternative
Tocar cada regla individualmente añadiendo el campo nuevo explícito en su
`Adjustment.new(...)` (10 ediciones para R1-R10 al añadir
`excluded_muscle_groups` en NUTRI-002), sin ningún punto central.

## Why
`Data.define` de Ruby **no soporta valores por defecto** al construir con
`.new(...)` — omitir una keyword lanza `ArgumentError: missing keyword`
(confirmado empíricamente en NUTRI-002). Cada campo nuevo en un tipo
compartido obliga a tocar todos los call sites existentes de una forma u
otra. Repetir el default en cada subclase (10 sitios) es ruido puro y un
sitio más para que alguien olvide el campo nuevo al escribir R12; un factory
method en `Base` centraliza el default una sola vez, y las reglas solo pasan
lo que de verdad cambian.

## Accepted cost
Una capa de indirección más (`build_adjustment` en vez de `Adjustment.new`
directo) — quien lea una regla por primera vez tiene que saber que ese
método existe en `Base`. Se acepta porque el coste de NO centralizarlo
(olvidar el campo nuevo en una regla futura, con un `ArgumentError` en
tiempo de ejecución) es peor.
