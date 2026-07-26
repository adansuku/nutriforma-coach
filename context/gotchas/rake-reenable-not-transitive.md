# Rake::Task#reenable no alcanza a las prerequisites

Reenable + invoke de una task **agregadora** (`task seed: %i[foods exercises recipes]`)
no reenable sus prerequisites. Rake marca "ya invocada" a nivel de cada task
individual, así que tras la primera invocación del proceso, `foods`/`exercises`/
`recipes` quedan marcadas como ejecutadas — una segunda invocación de `seed` en
el mismo proceso corre "en seco" (no re-ejecuta sus bloques).

Síntoma: en un test suite, el primer `it` que siembra el catálogo funciona;
un segundo `it` (mismo proceso, transacción distinta) obtiene un catálogo
vacío — intermitente si el orden de specs es aleatorio.

Fix: reenable recursivamente todo el grafo de prerequisites, no solo la task
raíz:
```ruby
def reenable_recursively(task)
  task.prerequisite_tasks.each { |t| reenable_recursively(t) }
  task.reenable
end
```

Ver `backend/spec/support/catalog_seed_helper.rb` y
[[e2e-specs-against-real-seed]].
