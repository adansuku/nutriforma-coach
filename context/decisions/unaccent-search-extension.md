# Unaccent extension for backoffice search

**Date**: 2026-10-25

## Decision
Enable Postgres's native `unaccent` extension and use it in
`BackofficeSearchQuery` (`unaccent(name) ILIKE unaccent(?)`) so searching
"salmon" finds catalog items named "Salmón" (`lib/tasks/catalog.rake` uses
accented Spanish names).

## Discarded alternative
A full-text search gem (pg_search, Elasticsearch) — discarded as an
unnecessary new dependency given the current catalog volume (~55 foods, ~46
exercises, ~28 recipes); a native extension covers the actual need (accent
folding) without adding a library to maintain.

## Why
Plain `ILIKE` does not fold accents in Postgres; without this, a very common
admin query (typing without accents) would silently return nothing for most
of the seeded catalog, which uses Spanish diacritics.

## Accepted cost
One additive, reversible migration
(`db/migrate/20261025143954_enable_unaccent_extension.rb`, `enable_extension
"unaccent"` inside `change`). No data touched, no destructive operation.
