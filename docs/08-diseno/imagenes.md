# Imágenes del catálogo

**Versión 1.0 — 2026-10-25.** Cierra la decisión que NUTRI-011 y la épica de IA
dejaban abierta: de dónde salen las fotos de recetas y ejercicios **mientras no
existe la plantilla de marca con IA** (MVP 3).

## Decisión

Origen provisional: **Unsplash** (`images.unsplash.com`), con licencia Unsplash
—uso comercial permitido, atribución no obligatoria— y registro de origen y
crédito por imagen. Sustitución por fotografía propia o por la plantilla de IA
en el MVP 3, sin cambiar el modelo de datos.

Precedente: el mockup de venta ya usa este origen y lo declara en su pie
(`docs/08-diseno/mockup/index.html`: «Fotos: Unsplash (licencia libre), a
sustituir por fotografía propia en el material definitivo»).

## Modelo de datos

Migración aditiva sobre `recipes` y `exercises` (el campo `image_url` ya existe):

| Columna | Tipo | Valores |
|---|---|---|
| `image_origin` | string, nullable | `stock` · `own` · `ai`. `placeholder` lo calcula `image_source` y **no** se almacena |
| `image_credit` | string, nullable | `Unsplash` + autor si se conoce; `Nutriforma` para propias/IA |

Reglas:
- `image_url` presente ⇒ `image_origin` presente (validación de modelo).
- `image_url` vacío ⇒ sin origen: `image_source` devuelve `placeholder` y la UI
  pinta el fallback. El valor `placeholder` no se guarda, para distinguir «sin
  foto» de «foto provisional».
- `image_origin = ai` convive con `status` + `ai_origin` existentes: la imagen
  de IA entra en borrador y se revisa con el mismo flujo que el resto.
- Validación de URL: `https`, sin espacios, ≤ 500 caracteres. El origen es la
  señal de confianza, no el host: así las imágenes propias o de IA no necesitan
  cambiar la validación.

## Formato y encuadre

- Relación de aspecto única: **16:9**.
- Tamaño servido: **1600×900** para catálogo (`?w=1600&h=900&fit=crop`),
  ≤ 300 KB. Las tarjetas usan `?w=600&h=338&fit=crop`.
- Encuadre: sujeto centrado, sin texto quemado, sin marcos, sin filtros.
- Fondo y luz coherentes: natural, claro, sin saturación artificial.

## Pool provisional verificado

Nueve fotos reales (todas comprobadas con HTTP 200 el 2026-10-25). Se reutilizan
por categoría; la unicidad por ítem llega con la plantilla de marca.

| Clave | URL base (`https://images.unsplash.com/photo-…?w=1600&h=900&fit=crop`) | Uso |
|---|---|---|
| `food_bowl` | `photo-1512621776951-a57141f2eefd` | Bols, legumbres, quinoa, ensaladas |
| `food_plate` | `photo-1546069901-ba9599a7e63c` | Platos principales con proteína |
| `food_breakfast` | `photo-1540189549336-e6e99c3679fe` | Desayunos, snacks, batidos |
| `ex_cardio` | `photo-1483721310020-03333e577078` | Carrera, trail, cardio |
| `ex_strength` | `photo-1552674605-db6ffd4facb5` | Fuerza y movilidad |
| `ex_home` | `photo-1571019613454-1cb2f99b2d8b` | Fuerza en casa / peso corporal |
| `ex_gym` | `photo-1534438327276-14e5300c3a48` | Fuerza en gimnasio |
| `hero_trail` | `photo-1476480862126-209bfaa8edc8` | Cabeceras, onboarding |
| `hero_nature` | `photo-1441974231531-c6227db76b6e` | Cabeceras, estados vacíos |

### Mapa por ítem

Recetas, por tags (determinista, en este orden):
- `prebiotic` o `fermented` → `food_breakfast`
- `high_fiber` o `plant_diversity` → `food_bowl`
- resto (platos principales con proteína) → `food_plate`

Ejercicios:
- `type = cardio` → `ex_cardio`
- `type = strength` + `equipment = gym` → `ex_gym`
- `type = strength` + `equipment = home` → `ex_home`
- `type = mobility` o `technique` (técnica de boxeo, pádel, natación…, NUTRI-049) → `ex_strength`

El seed aplica este mapa de forma determinista (mismo ítem → misma foto) y es
idempotente: refresca las fotos de banco y no reescribe una imagen que ya tenga
`image_origin = own` o `ai`.

**Paso de despliegue:** las fotos las puebla `db:seed` (tarea `catalog:seed`).
`db:prepare` no lo hace; en producción hay que ejecutar el seed una vez tras
cada despliegue que añada ítems al catálogo.

## Fallback de marca

Cuando `image_url` es nulo, ni la app ni el admin intentan descargar nada:

- Fondo `surface` (`#f4f6f5`), relación 16:9, monograma «N» en `green` al 25 %
  del alto, centrado. Sin texto ni iconos.
- App: `PhotoCard` sin `imageUrl` pinta el bloque `surface` con el monograma.
- Admin: mismo SVG servido en `/images/catalog-placeholder.svg`.
- El fallback **no** se guarda en `image_url`: nulo significa nulo, y así se
  distingue «sin foto» de «foto provisional».

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 90" role="img" aria-label="Sin imagen">
  <rect width="160" height="90" fill="#f4f6f5"/>
  <text x="80" y="52" text-anchor="middle" font-family="Barlow Condensed, sans-serif"
        font-size="34" font-weight="700" fill="#18c26a">N</text>
</svg>
```

## Criterios de aceptación (NUTRI-011)

- Toda receta y ejercicio publicado tiene `image_url` + `image_origin`.
- Ninguna pantalla se rompe con `image_url` nulo (fallback).
- El seed es idempotente y no pisa imágenes propias o de IA.
- El admin muestra vista previa y el origen de la imagen.

## Cuándo se sustituye

- Foto propia disponible → `own`, crédito `Nutriforma`.
- Plantilla de marca con IA (MVP 3) → `ai`, entra en borrador y pasa por la cola
  de revisión existente. Mismo campo, sin migración nueva.
