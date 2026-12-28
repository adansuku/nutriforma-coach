# A session block's description is read by the athlete

`Calendar::BlockCopy` copies a session block's `description` into
`sessions.notes`, which the app shows as «Notas de tu entrenador» and the plan
PDF prints. Text written for the coach must not go there.

- Global templates (NUTRI-114) are the exception: their description is for the
  coach, so it is not copied when applied, and `Blocks::DuplicateBlock` clears
  it on the session copies.
- Row `notes` (exercises, recipes) always reach the athlete, templates
  included: write them addressed to the athlete in `db/catalog/templates`.
