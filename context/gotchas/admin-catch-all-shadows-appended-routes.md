# The `/admin/*` catch-all shadows routes appended later

## What happens
A spec that appends a probe route under `/admin/…` gets a 404 instead of its controller.

## Why
`config/routes.rb` ends with catch-all routes for `admin/*path` (NUTRI-102); anything drawn afterwards never matches.

## How to avoid
Declare new `/admin` routes above the catch-all. In specs, append probe routes outside `/admin`.
