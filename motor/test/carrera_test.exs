defmodule Cotizador.CarreraTest do
  use ExUnit.Case, async: true

  alias Cotizador.Contador

  # Ninguna espera es infinita: si algo se atora, la prueba falla en un segundo.
  @limite 1_000

  test "dos procesos que leen el mismo total antes de escribir no pierden ningún incremento" do
    contador = Contador.nuevo()
    prueba = self()

    # Cada proceso avisa "ya leí" y se queda esperando permiso para seguir.
    # Así los dos leen antes de que cualquiera escriba, siempre, no "a veces".
    procesos =
      for _ <- 1..2 do
        Task.async(fn ->
          Contador.incrementar(contador, fn ->
            send(prueba, {:lei, self()})

            receive do
              :sigue -> :ok
            after
              @limite -> exit(:nadie_me_libero)
            end
          end)
        end)
      end

    # Primero se juntan los dos avisos; hasta entonces nadie ha escrito.
    lectores =
      for _ <- 1..2 do
        assert_receive {:lei, pid}, @limite
        pid
      end

    # Ahora sí se liberan los dos y se espera a que terminen.
    Enum.each(lectores, &send(&1, :sigue))
    Enum.each(procesos, &Task.await(&1, @limite))

    assert Contador.total(contador) == 2
  end
end
