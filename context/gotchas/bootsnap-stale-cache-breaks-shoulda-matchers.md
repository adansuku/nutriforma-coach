# Cache de bootsnap obsoleto rompe shoulda-matchers en el contenedor `web`

`bundle exec rspec` en el contenedor `web` compartido puede fallar al cargar
`spec/rails_helper.rb` con:

```
NameError: uninitialized constant Shoulda
  Shoulda::Matchers.configure do |config|
```

pese a que `shoulda-matchers` está en el `Gemfile`/`Gemfile.lock` y
`Bundler.require(*Rails.groups)` lo carga bien en una consola Ruby aislada.
La causa es un cache de bootsnap (`tmp/cache/bootsnap`, compartido entre
sesiones por el bind-mount de `bin/dev`) que quedó desincronizado tras
cambios recientes en el `Gemfile.lock` — probablemente por varias sesiones
de desarrollo tocando el mismo contenedor en paralelo.

`bundle exec bootsnap clean` **no** lo arregla (limpia otra caché). El fix es
desactivar bootsnap para esa ejecución:

```bash
./bin/dev exec web bash -c "DISABLE_BOOTSNAP=1 RAILS_ENV=test bundle exec rspec ..."
```

No es un bug del código del proyecto — es infraestructura del contenedor de
desarrollo compartido. Si vuelve a aparecer, no perder tiempo depurando
`Gemfile`/`bundle check`: usar `DISABLE_BOOTSNAP=1` primero.
