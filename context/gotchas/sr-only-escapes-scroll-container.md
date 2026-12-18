# Visually hidden text can widen the page from inside a scrolling table

`sr-only` is `position: absolute`. Inside an `overflow-x-auto` wrapper that is not
positioned, its containing block is outside the wrapper, so a hidden column header at
the far right of a wide table makes the whole page scroll horizontally on phones
(NUTRI-104, `/admin/organizations`: 575 px at 375). Add `relative` to the wrapper.
