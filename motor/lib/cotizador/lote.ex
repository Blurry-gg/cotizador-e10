defmodule Cotizador.Lote do
  @moduledoc """
  Resumen de un lote cotizando cada embarque en su propio proceso.

  Da exactamente lo mismo que `Cotizador.resumen/2`. La diferencia no se ve en el
  resultado, sino en cómo se calcula:

    * Cada embarque se cotiza en una tarea aparte (`Task.async_stream/3`). La tarea
      recibe su embarque y las reglas, llama a `Cotizador.cotizar/2`, que es pura, y
      regresa su resultado como mensaje. No hay estado compartido: ni `Agent`, ni
      `:ets`, ni un acumulador que todos escriban.
    * Solo el proceso que llama a `resumen/2` acumula. Recibe los resultados uno por
      uno y los pasa a `Cotizador.resumir/2`, la misma función que usa el motor.

  El orden de los rechazados se conserva porque `Task.async_stream/3`, con
  `ordered: true`, entrega cada resultado en la posición en que entró su embarque.
  Si la tarea del embarque 3 termina antes que la del 1, su resultado espera hasta
  que salga el del 1. Por dentro, el stream lleva el índice de entrada de cada tarea.
  """

  # Cada cotización es un cálculo de microsegundos. Si una tarde más que esto, algo
  # está mal y es mejor fallar que esperar para siempre.
  @limite 5_000

  @doc "Cotiza el lote en paralelo y regresa el mismo resumen que `Cotizador.resumen/2`."
  def resumen(embarques, reglas) do
    embarques
    |> Task.async_stream(&{&1, Cotizador.cotizar(&1, reglas)},
      ordered: true,
      timeout: @limite
    )
    |> Enum.map(&resultado/1)
    |> Cotizador.resumir(reglas)
  end

  # Cada tarea regresa {:ok, {embarque, resultado}}, con el embarque completo para que
  # el resumen tenga su id y su puente. Si una tarea falla, la tarea está ligada a
  # este proceso y la falla se propaga: el resumen no se arma a medias.
  defp resultado({:ok, par}), do: par
end
