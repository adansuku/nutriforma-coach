# Plan + tasks: NUTRI-102

## Strategy
One shared 404 partial, a rescue in each base controller, catch-all routes last, three static pages.

## Files to touch
- `backend/config/routes.rb`
- `backend/app/controllers/backoffice/base_controller.rb`
- `backend/app/controllers/backoffice/panel/base_controller.rb`

## New files
- `backend/public/404.html`, `422.html`, `500.html`
- `backend/spec/requests/backoffice/error_pages_spec.rb`

## Safety net
- Reversibility: revert the commit. No DB change.

## Tasks
- [x] 1. 404 page + rescue_from in both base controllers, i18n, specs
- [x] 2. Catch-all route(s) under /admin, specs
- [x] 3. Static 404/422/500 pages, specs
- [x] 4. Coverage audit and full gates
- [x] 5. User manual and docs
