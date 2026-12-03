# Taller 8 · Actualización perdida

**Número de control:** C21100487 · **Equipo:** E10

## Commits

| Paso | Commit | Estado de `carrera_test.exs` |
|---|---|---|
| Contador de la plantilla, sin cambios | [`356d61b`](https://github.com/Blurry-gg/cotizador-e10/commit/356d61b7a88766588b719cbedc2e12a6da114e19) | (todavía no existe) |
| **Prueba que falla** | [`a0ce866`](https://github.com/Blurry-gg/cotizador-e10/commit/a0ce86673d2797e7fc1e6c07d19d57a45d97a768) | ❌ `left: 1, right: 2`, siempre |
| Corrección | [`9a95a3e`](https://github.com/Blurry-gg/cotizador-e10/commit/9a95a3e785b05c4a594d1069e37106714ecf8901) | ✅ pasa, la misma prueba sin tocarla |

## 1. Qué pasa si dos procesos leen antes de que cualquiera escriba

`incrementar/2` hace tres pasos separados: **leer** el total, calcular `actual + 1` y **escribir**. Entre leer y escribir, otro proceso puede meterse:

```
tiempo   proceso A                 tabla ETS    proceso B
  1      lee total  -> 0               0
  2                                    0        lee total  -> 0
  3      escribe 0 + 1                 1
  4                                    1        escribe 0 + 1
                                    total = 1   (se perdió el incremento de A)
```

Los dos calcularon con el mismo valor viejo (0), así que el segundo en escribir **pisa** al primero. Hubo dos incrementos y el total quedó en 1. Normalmente la ventana entre leer y escribir dura microsegundos, por eso la carrera sale "a veces".

## 2. Cómo la prueba la reproduce siempre

La prueba (`motor/test/carrera_test.exs`) usa el callback `despues_de_leer` para **detener** a cada proceso justo en esa ventana:

1. Lanza dos procesos con `Task.async`. Cada uno llama a `incrementar/2` con un callback que hace dos cosas: manda `{:lei, self()}` a la prueba y se queda en `receive` esperando `:sigue`.
2. La prueba junta **los dos** avisos con `assert_receive`. En ese momento los dos ya leyeron 0 y ninguno ha escrito: es justo el paso 2 del dibujo, pero forzado.
3. Libera a los dos con `send(pid, :sigue)` y espera a que terminen con `Task.await`.
4. Comprueba que `total == 2`. Con la plantilla da 1 todas las veces (lo corrí varias veces seguidas: siempre `left: 1, right: 2`).

No hay `Process.sleep`: el orden lo imponen los mensajes, no el reloj. Todas las esperas tienen límite (`@limite 1_000` en `assert_receive`, en el `receive ... after` del callback y en `Task.await`), así que si algo se atora la prueba falla en un segundo en vez de colgarse.

## 3. La corrección

El problema es que el total es **estado compartido**: una tabla `:public` que todos leen y escriben. La corrección quita lo compartido. Ahora el total vive en el estado de **un solo proceso dueño**:

```elixir
defp poseer(total) do
  receive do
    {:incrementar, de, ref} -> send(de, {ref, :ok}); poseer(total + 1)
    {:total, de, ref}       -> send(de, {ref, total}); poseer(total)
  end
end
```

- `nuevo/0` arranca ese proceso con `spawn_link(fn -> poseer(0) end)` y regresa su pid.
- `incrementar/2` y `total/1` ya no tocan el total. Le **mandan un mensaje** al dueño y esperan la respuesta que trae su misma referencia (`make_ref()`), con `after` como límite.
- El dueño saca **un mensaje a la vez** de su buzón. Leer el total y sumar uno pasan dentro del mismo mensaje, así que ya no se pueden intercalar. Si llegan dos `:incrementar` juntos, uno espera en el buzón y el total pasa de 0 a 1 y luego a 2.
- El total ni siquiera es una variable que se reasigna: es el argumento de `poseer/1`, y cada mensaje produce la siguiente llamada con el valor nuevo.

### Se conserva la firma pública

`nuevo/0`, `total/1` e `incrementar(contador, despues_de_leer \\ fn -> :ok end)` se llaman igual. Por eso la **misma** prueba, sin cambiar una línea, pasa después de la corrección.

### Por qué el callback va fuera de la parte serializada

`despues_de_leer.()` se ejecuta **en el proceso que llama**, antes de mandar el mensaje, no dentro de `poseer/1`. Si corriera dentro del dueño, el primer callback lo dejaría detenido esperando `:sigue`. El segundo `:incrementar` se quedaría en el buzón, su callback nunca correría y la prueba nunca recibiría el segundo `{:lei, _}`. `assert_receive` se vencería y la prueba fallaría por bloqueo, no por la carrera. Además, un callback lento detendría a todos los que quieren contar. Con el callback afuera, lo que tarde ese código solo detiene a quien lo llamó.

## Cómo lo verifico

```
cd motor
git checkout a0ce866 -- lib/cotizador/contador.ex && mix test test/carrera_test.exs   # falla: left 1, right 2
git checkout HEAD -- lib/cotizador/contador.ex && mix test test/carrera_test.exs      # pasa
mix test                                                                               # 17 pruebas en verde
```
