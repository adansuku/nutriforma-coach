# Plan + tasks: NUTRI-114

## Strategy
Backend foundation and YAML content in parallel (the file format below is the contract), then the panel, then tests and docs.

## File format
```yaml
# db/catalog/exercises/padel.yml
sport: padel
exercises:
  - name: "Pádel: …"          # unique in the whole global catalog, also vs catalog.rake / lib/catalog
    type: technique            # strength | cardio | mobility | technique
    muscle_group: shoulders    # Exercise::MUSCLE_GROUPS
    equipment: null            # home | gym | null
    level: beginner            # beginner | intermediate | advanced | null
    metrics: [sets, reps]      # subset of the sport's metrics, at least one
    instructions: |-           # 2–4 short steps, one per line, in Spanish
      …
# db/catalog/templates/padel.yml
sport: padel                   # absent in nutrition.yml
templates:                     # children before parents
  - key: padel-preseason-week  # unique in all files, stored in blocks.catalog_key
    kind: training_week        # any Block::KINDS
    name: "…"                  # ≤ 120 chars
    description: "…"
    session_type: technique    # training_session only; one of the sport's session types
    tags: [pretemporada]
    sport: strength            # optional, overrides the file's sport
    status: published          # optional, default published
    exercises:                 # training_session; `exercise` is a global exercise name
      - { exercise: "Pádel: …", sets: 3, reps: "10", duration_seconds: 60, distance_m: 100, intensity: "RPE 7", rest_seconds: 60, rounds: 3, notes: "…", metrics: { rpe: 7 } }
    recipes:                   # meal / nutrition_day; `recipe` is a global recipe name
      - { recipe: "Pollo con arroz y brócoli", servings: 1, meal_type: lunch, time: "14:00" }
    slots:                     # week / program; program days are multiples of 7
      - { day: 0, block: padel-technique-session }
```

## Files to touch
- `backend/app/models/block.rb`, `app/queries/blocks_query.rb`, `app/services/blocks/{duplicate_block,scale_block}.rb`, `app/services/calendar/apply_block.rb`, `app/services/generate_training_plan.rb`, V1 and panel block controllers, `lib/tasks/catalog.rake`, locales, docs.

## New files
- Migration, `backend/db/catalog/**`, catalog loaders, `library_templates` controller and views, specs, manual chapter.

## Safety net
- Reversibility: revert the PR; columns are additive. Templates can be retired with `status: draft`.
- What can break: duplicate/scale/apply of own blocks (covered by existing specs).

## Characterization tests
- [x] Existing block, library, calendar and engine specs stay green unchanged.

## Tasks
- [x] 1. Migration (nullable organization, `catalog_key`, `engine_candidate`), model, policy specs, engine filter.
- [x] 2. Duplicate (deep for global), scale, apply, query `origin`, V1 API, serializer, contract and schema docs.
- [x] 3. Loaders + `catalog:templates`, idempotence specs.
- [x] 4. Content: strength, general, road, trail, cycling, swimming, nutrition.
- [x] 5. Content: padel, boxing, hyrox, crossfit.
- [x] 6. Content spec over the real files (minimums, metrics, references).
- [x] 7. Panel: library tab, preview, duplicate, sport filter on blocks, apply dialog; request specs.
- [x] 8. Coverage audit and full gates.
- [x] 9. Docs: vision, context, manual chapter and screenshots.
