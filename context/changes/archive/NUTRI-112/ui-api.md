# NUTRI-112 — base API for the screen work (task 1)

## Tokens (`@/constants/theme`)
- `Spacing.screen` = 20: side margin of EVERY screen (replaces 16/28/hand-written 20). `Spacing.half` (2) only for hairline nudges.
- `Type.step` (17/26 medium): numbered instructions (technique, recipe method), replaces loose 20 px.
- `Type.badge` (14 bold): only the number of a counter badge.
- `Type.label` (14): tab bar only (and inside `Chip`). Any other text ≥ 15 px (`Type.secondary` / `secondaryStrong`).
- `AuthMaxWidth` = 460: welcome, login, forgot/reset password, not found. Everything else `AppMaxWidth` (560), including messages and Tu entrenador.
- Colors (`useColors()`): `missed` (not fulfilled, muted warm, not red; `Brand.missed` for SVG), `dangerText` (danger text/icon on surface), `dangerSoft` (danger notice fill).

## API client (`@/api/client`)
- `REQUEST_TIMEOUT_MS = 20_000`; `RequestOptions.timeoutMs?`.
- `type ErrorKind = 'offline' | 'timeout' | 'server' | 'http'`; `ApiError { status; kind }` (status 0 for offline/timeout).
- `errorKind(e)` (non-ApiError → 'server'), `isNotFound(e)` (404), `errorMessage(e)` (message to show for action failures).

## Hook (`@/hooks/use-resource`)
```ts
useResource<T>(loader: () => Promise<T>, deps, options?: { onFocus?: boolean; notFoundAsEmpty?: boolean })
  => { status: 'loading'|'ready'|'error'; data: T|null; error; kind: ErrorKind|null; refreshing; reload(); setData() }
```
- `loading` only until the first answer; later reloads keep `ready` with `refreshing`. A failed background refresh keeps the data (`status: 'ready'`, `error`/`kind` set). `reload` after an error goes back to `loading`. `notFoundAsEmpty`: 404 → ready with `data = null`. Stale answers ignored.
- `onFocus: true` uses expo-router `useFocusEffect`; tests must mock it, e.g. `useFocusEffect: (cb) => { jest.requireActual('react').useEffect(cb, [cb]); }` (see `progress-screen.test.tsx`).
```tsx
const plan = useResource(() => api.get(id), [id], { onFocus: true, notFoundAsEmpty: true });
if (plan.status === 'loading') return <SkeletonCard />;
if (plan.status === 'error') return <ErrorState kind={plan.kind} onRetry={plan.reload} />;
if (!plan.data) return <EmptyState title={t('…')} message={t('…')} />;
// Never offer «Generar»/«Crear» on status 'error'.
```

## Components (`@/components/ui/<file>`, named exports)
- `error-state` → `ErrorState { kind?, onRetry?, retrying?, title?, message? }` — offline/timeout/server texts built in, role alert, «Reintentar» only with `onRetry`.
- `empty-state` → `EmptyState { title, message?, icon? (Ionicons), actionLabel?, onAction? }`.
- `skeleton` → `Skeleton {children, style?}`, `SkeletonBlock { width?, height?, radius?, onBackground?, style? }`, presets `SkeletonCard { lines? }`, `SkeletonList { rows? }`, `SkeletonMetric`. Announced «Cargando…», static under Reduce Motion.
- `inline-notice` → `InlineNotice { message, tone?: 'success'|'info'|'danger', title? }` (Reveal + live region; danger = alert).
- `tag` → `Tag { label, tone?: 'neutral'|'green' }` — static label, never use `Chip` for non-pressable info.
- `checkbox` → `Checkbox { label, checked, onPress, disabled? }`.
- `metric-tile` → `MetricTile { label, value, onSurface? }` + `MetricRow { children }` (wraps).
- `settings-section` → `SettingsSection { title?, children }` + `SettingRow { label, detail?, icon?, onPress?, trailing?, variant?: 'default'|'danger', external?, accessibilityRole?, accessibilityState?, accessibilityHint? }` (≥56 px; switch rows: `onPress={toggle}`, `accessibilityRole="switch"`, `accessibilityState={{checked}}`, `trailing={<Switch/>}`).
- `confirm-block` → `ConfirmBlock { title, message?, confirmLabel, onConfirm, onCancel, cancelLabel?, busy?, error? }` — THE way to confirm destructive actions (danger button + tertiary cancel).
- `icon-button` → `IconButton { icon, label, onPress, showLabel?, count?, accessibilityLabel?, accessibilityHint?, badgeTestID? }`.
- `effort-scale` → `EffortScale { value, onChange, label?, disabled? }`, `effortWord(level)`.
- `message-bubble` → `MessageBubble { body, time, mine, author?, children? }`.
- `brand-mark` → `BrandMark { size? = 56, accessibilityLabel? }` — the single «N» mark.
- `field` → `Field` (same props, own focus state; use its `error` prop, never repaint errors or override its style).
- `button` → `Button` variants `primary|secondary|tertiary|danger` + `onSurface?` (tertiary on a surface card). `danger` only inside `ConfirmBlock`; entry points to destructive actions are `SettingRow variant="danger"` or `TextButton tone="danger"`.

## i18n
`common.retry`, `common.loading`, `common.{offline,timeout,server,request}Error`, `common.{offline,timeout,server}{Title,Body}`, `ui.*`.
