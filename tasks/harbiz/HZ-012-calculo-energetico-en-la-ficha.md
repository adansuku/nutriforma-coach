# HZ-012: Gasto energético y objetivo calórico calculados en la ficha

- **Área:** backend (backoffice)
- **Tipo:** automatización + UX
- **Valor:** 🟡 bajo · **Esfuerzo:** S

## Qué hace Harbiz

La ficha del cliente tiene un bloque de gasto calórico: metabolismo basal,
gasto total y kcal para perder o ganar peso. La organización elige la fórmula
del basal (Mifflin-St Jeor, Harris-Benedict, Owen o la media) y si incluye la
termogénesis de los alimentos. En la cuenta revisada, el basal sale calculado,
pero el **gasto total queda vacío** porque el factor de actividad hay que
ponerlo a mano.

## Problema para el entrenador

Para decidir las kcal del plan de dieta, el entrenador hace la cuenta fuera
(calculadora o hoja de cálculo) y la copia.

## Propuesta para Nutriforma

1. En la ficha (NUTRI-073), un bloque «Energía» con el basal, el gasto total y
   las kcal objetivo **que ya calcula el motor** (`docs/05-reglas`), con el
   factor de actividad deducido de los días y el tipo de entreno del perfil, y
   una explicación corta de cada cifra.
2. Se recalcula solo cuando cambia el peso (check-in o medidas).
3. Botón «Usar como objetivo» que fija el `target_kcal` del plan de nutrición
   que cubre las próximas fechas (una edición del calendario, deshacible), y
   que HZ-010 usa al escalar.
4. Opcional por organización: fórmula del basal. Por defecto, la del motor.
   Valores **provisionales hasta que los valide el socio experto**.

## Alcance

### Dentro
- Bloque en la ficha, recálculo y botón de objetivo.

### Fuera
- Cambiar las fórmulas del motor del deportista sin entrenador.

## Criterios de aceptación
- Un cliente con perfil completo ve las tres cifras sin escribir nada.
- Tras un check-in con otro peso, las cifras cambian.

## Relación con el backlog
- Reutiliza el motor de reglas (NUTRI-013/021) y la ficha (NUTRI-073).
