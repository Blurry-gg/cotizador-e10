# Taller 9 · Elegir el modelo correcto

**Número de control:** C21100487 · **Equipo:** E10

En el proyecto resolvimos el mismo cotizador con tres modelos distintos:

| Modelo | Dónde está en el repositorio |
|---|---|
| Funciones puras con datos inmutables | `motor/lib/cotizador.ex` (Elixir) y `src/modelo.ts` (TypeScript) |
| Reglas declarativas | `reglas/cotizador.pl` + `reglas/variante.pl` (Prolog) y `reglas/resumen.sql` |
| Procesos concurrentes | `motor/lib/cotizador/contador.ex` (taller 8) y el lote de la entrega `final` |

## Escenario 1 · Agregar un recargo

**Elijo: reglas declarativas (Prolog).**

**Justificación.** En Prolog un recargo es un hecho en `variante.pl`, no código. Supongamos un tipo nuevo, `perecedera`, con 12 % y una cuota fija de 30000 centavos. Basta con agregar una línea:

```prolog
% reglas/variante.pl
recargo(general, 0, 0).
recargo(refrigerada, 18, 0).
recargo(peligrosa, 30, 50000).
recargo(sobredimensionada, 35, 150000).
recargo(perecedera, 12, 30000).      % <- el cambio completo
```

`cotizador.pl` no se toca, porque ninguna regla nombra un tipo de carga en particular:

- `monto_recargo/4` busca el porcentaje y la cuota fija del tipo con `recargo(Tipo, P, Fija)`.
- El rechazo de tipos desconocidos pregunta por esos mismos hechos: `rechazo(embarque(_, _, _, Tipo, _, _, _), tipo_desconocido) :- \+ recargo(Tipo, _, _).` En cuanto existe el hecho, `perecedera` deja de rechazarse y empieza a cotizarse, sin una segunda lista que haya que mantener sincronizada.

En el motor de Elixir el mismo cambio toca dos lugares, el mapa `recargo` de las reglas y la lista de tipos válidos:

```elixir
# motor/lib/cotizador.ex
@tipos [:general, :refrigerada, :peligrosa, :sobredimensionada]
defp validar(%{tipo: t}, _reglas) when t not in @tipos, do: {:error, :tipo_desconocido}
```

Si alguien agrega el recargo y olvida `@tipos`, el tipo nuevo se rechaza aunque tenga tarifa. En Prolog ese descuido no puede pasar, porque el hecho que define el recargo también es el que dice que el tipo existe.

**Limitación.** Prolog no avisa cuando un hecho está mal escrito. Si se teclea `recargo(perecederra, 12, 30000)`, el programa compila sin errores y los embarques `perecedera` salen como `tipo_desconocido`. Tampoco hay tipos que prueben que el hecho trae tres argumentos numéricos. Por eso el cambio debe ir acompañado de una prueba en `aceptacion.plt` que cotice un embarque del tipo nuevo y revise el monto exacto.

## Escenario 2 · Procesar mil embarques conservando el orden de los rechazos

**Elijo: procesos concurrentes (Elixir), sobre el motor de funciones puras.**

**Justificación.** Cotizar un embarque no depende de ningún otro: `Cotizador.cotizar/2` es pura, solo recibe el embarque y las reglas. Eso permite repartir los mil embarques en procesos sin que compartan nada. Hoy `resumen/2` los cotiza uno tras otro:

```elixir
# motor/lib/cotizador.ex
embarques
|> Enum.map(&{&1, cotizar(&1, reglas)})
|> Enum.reduce(inicial, &acumular/2)
|> cerrar()
```

La versión concurrente solo cambia el paso que cotiza. Cada embarque se cotiza en su propio proceso con `Task.async_stream/3`, y la acumulación sigue siendo secuencial y pura:

```elixir
embarques
|> Task.async_stream(&{&1, cotizar(&1, reglas)}, ordered: true)
|> Enum.map(fn {:ok, par} -> par end)
|> Enum.reduce(inicial, &acumular/2)
|> cerrar()
```

**Cómo se conserva el orden.** `Task.async_stream` con `ordered: true`, que es su valor por omisión, entrega los resultados **en el orden en que entraron los embarques**, aunque los procesos terminen en otro orden. Por eso `acumular/2` ve los rechazos en orden de llegada, y `cerrar/1` los invierte una sola vez, igual que en la versión secuencial. Ningún proceso escribe en un acumulador común: cada uno solo regresa su resultado.

El taller 8 muestra por qué eso importa. En `contador.ex`, dos procesos que leían y escribían la misma tabla `:ets` perdían incrementos (`carrera_test.exs` daba 1 en vez de 2). Se corrigió dándole el total a **un solo proceso dueño** que atiende un mensaje a la vez. En el lote ni siquiera hace falta un dueño, porque no hay estado compartido que proteger.

**Limitación.** Con embarques tan baratos de cotizar, crear y coordinar procesos puede costar más que el cálculo mismo. Con mil embarques, la versión concurrente puede no ser más rápida que `Enum.map`. Además, ordenar los resultados obliga a esperar al proceso más lento antes de entregar los siguientes. La concurrencia vale la pena cuando cada cotización es costosa, por ejemplo si consultara un servicio externo. Por eso la entrega `final` pide medir ambas versiones antes de afirmar que una es mejor.

## Por qué no los otros modelos

| Escenario | Modelo descartado | Razón |
|---|---|---|
| Recargo | Funciones puras (Elixir/TS) | Funciona, pero el tipo aparece en dos lugares (`@tipos` y el mapa de recargos, o el tipo `Carga['tipo']` en TS) y hay que mantenerlos de acuerdo |
| Recargo | Procesos | No hay nada concurrente en agregar una tarifa; solo añadiría complejidad |
| Mil embarques | Reglas (Prolog) | `resumen/2` con `maplist` conserva el orden, pero es secuencial; no reparte el trabajo |
| Mil embarques | Funciones puras sin procesos | Es correcto y es la referencia contra la que se compara el lote, pero usa un solo núcleo |
