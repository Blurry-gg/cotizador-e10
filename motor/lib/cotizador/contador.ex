defmodule Cotizador.Contador do
  @moduledoc """
  Contador de cotizaciones que se puede usar desde varios procesos.

  El total no vive en una tabla que todos leen y escriben: vive en el estado
  de un solo proceso, el dueño. Los demás le mandan mensajes y él atiende uno
  a la vez, así que "leer y sumar uno" ya no se puede partir en dos.
  """

  # Ninguna espera es infinita: si el dueño no contesta, el que pregunta se cae.
  @limite 5_000

  @doc "Arranca el proceso dueño con el total en 0 y regresa su pid."
  def nuevo, do: spawn_link(fn -> poseer(0) end)

  @doc "Le pregunta el total al dueño."
  def total(contador), do: pedir(contador, :total)

  @doc """
  Suma uno al total.

  `despues_de_leer` corre en el proceso que llama, antes de mandar el mensaje,
  fuera de la parte serializada: si se atora, se atora quien llama, no el dueño.
  """
  def incrementar(contador, despues_de_leer \\ fn -> :ok end) do
    despues_de_leer.()
    pedir(contador, :incrementar)
  end

  # Manda la petición y espera la respuesta que trae su misma referencia.
  defp pedir(contador, peticion) do
    ref = make_ref()
    send(contador, {peticion, self(), ref})

    receive do
      {^ref, respuesta} -> respuesta
    after
      @limite -> exit({:sin_respuesta_del_contador, peticion})
    end
  end

  # El ciclo del dueño: el total es su argumento y cada mensaje produce el siguiente.
  defp poseer(total) do
    receive do
      {:incrementar, de, ref} ->
        send(de, {ref, :ok})
        poseer(total + 1)

      {:total, de, ref} ->
        send(de, {ref, total})
        poseer(total)
    end
  end
end
