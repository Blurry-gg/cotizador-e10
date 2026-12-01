# Taller 6 · Unificación paso a paso

Nombre: Israel De la Vega Hernandez
Número de control: C21100487
Equipo: 10

## Paso 2 · Trazar a mano

| # | ¿Unifican? | Ligaduras, o la regla que lo impide |
|---|---|---|
| 1 | Sí | `Id = 'EMB-1'`, `P = 5000`, `T = general`. Las ligaduras van para los dos lados: `Id` toma el valor del término 2 y `P` toma el del término 1. |
| 2 | No | Regla 3: los dos se llaman `cotizacion`, pero uno tiene 2 argumentos y el otro 3. Con distinta aridad ya no se compara nada más. |
| 3 | Sí | `X = a`, `R = [b, c]`. La cabeza se queda con el primero y la cola con el resto, que sigue siendo lista. |
| 4 | No | Regla 4: `[X, Y]` es una lista de exactamente dos elementos y `[a, b, c]` tiene tres. Después de `X = a` y `Y = b`, sobra la `c` contra `[]`. |
| 5 | Sí | `Colombia = colombia`. `Colombia` empieza con mayúscula, así que es una variable, no el átomo `colombia` (regla 2). |
| 6 | No | Regla 2: `X = a` en el primer argumento; en el segundo `X` ya vale `a`, y `a` no unifica con `b` (regla 1). |
| 7 | Sí | Primero `X = Y` (dos variables quedan unidas); luego `Y = a`, entonces `X = a` y `Y = a`. |
| 8 | Sí | `Id = 'EMB-2'`, `T = 950150`. El `_` unifica con el primer `950150` pero no guarda nada. |
| 9 | No | Regla 2: `T = 1` en el primer argumento de `cotizacion`; en el segundo `T` ya vale `1` y `1` no unifica con `2`. |
| 10 | No | Regla 4: `[C \| R]` necesita al menos un elemento y `[]` no tiene ninguno. Por eso la recursión sobre listas lleva una cláusula aparte para `[]`. |

## Paso 4 · El trazo

`?- aplica_descuento(8000, descuento(8000, 5, mas_de)).`

Primera cláusula que intenta:

`aplica_descuento(Peso, descuento(U, _, a_partir_de)) :- Peso >= U.` (es la primera en el archivo)

Qué pasa en su cabeza:

Se unifica `Peso = 8000`, luego dentro de `descuento(...)`: `U = 8000`, el `_` con `5`, y al final `a_partir_de` contra `mas_de`. Son dos átomos distintos y no unifican (regla 1), así que la cabeza falla. Se deshacen `Peso` y `U` y el cuerpo `Peso >= U` nunca se ejecuta.

Segunda cláusula:

`aplica_descuento(Peso, descuento(U, _, mas_de)) :- Peso > U.`

Qué pasa en su cabeza y en su cuerpo:

La cabeza sí unifica: `Peso = 8000`, `U = 8000`, el `_` con `5` y `mas_de = mas_de`. Pasa al cuerpo: `8000 > 8000` es falso, entonces la cláusula falla en el cuerpo. Ya no quedan más cláusulas de `aplica_descuento/2` para probar.

Respuesta final de Prolog:

`false`. Con el criterio `mas_de`, el peso exacto del umbral no lleva descuento. El criterio lo decidió la cabeza (qué cláusula unifica) y el peso lo decidió la guarda del cuerpo.
