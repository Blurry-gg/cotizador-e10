defmodule Cotizador do
  @moduledoc """
  Motor de cálculo del cotizador de cruce fronterizo de carga.

  Es puro: recibe el embarque y las reglas como datos y regresa un resultado.
  Ningún número de la variante vive aquí; todo sale de `reglas`.
  """

  @tipos [:general, :refrigerada, :peligrosa, :sobredimensionada, :perecedera]

  @doc """
  Cotiza un embarque con las reglas dadas.

  Regresa `{:ok, cotizacion}` o `{:error, motivo}` con el primer motivo de rechazo.
  """
  def cotizar(embarque, reglas) do
    with :ok <- validar(embarque, reglas) do
      {:ok, calcular(embarque, reglas)}
    end
  end

  @doc """
  Cotiza un lote de embarques y resume el resultado.

  Regresa `%{cotizados: n, rechazados: [{id, motivo}, ...], total: centavos, por_puente: %{...}}`.
  Los rechazados van en el orden en que llegaron y `por_puente` trae siempre todos los puentes.
  """
  def resumen(embarques, reglas) do
    embarques
    |> Enum.map(&{&1, cotizar(&1, reglas)})
    |> resumir(reglas)
  end

  @doc """
  Arma el resumen a partir de pares `{embarque, resultado_de_cotizar}`, en orden de llegada.

  Es la parte que no depende de quién cotizó: la usa `resumen/2`, que cotiza uno tras otro,
  y `Cotizador.Lote.resumen/2`, que cotiza cada embarque en su propio proceso.
  """
  def resumir(pares, reglas) do
    # Los puentes salen de las reglas, todos en 0, para que siempre estén aunque nadie los cruce.
    por_puente = Map.new(reglas.cuota_puente, fn {puente, _cuota} -> {puente, 0} end)
    inicial = %{cotizados: 0, rechazados: [], cotizaciones: [], por_puente: por_puente}

    pares
    |> Enum.reduce(inicial, &acumular/2)
    |> cerrar()
  end

  # Una cláusula por resultado de cotizar: el que pasó suma, el rechazado se anota.
  defp acumular({embarque, {:ok, cotizacion}}, acc) do
    %{
      acc
      | cotizados: acc.cotizados + 1,
        cotizaciones: [cotizacion | acc.cotizaciones],
        por_puente: Map.update!(acc.por_puente, embarque.puente, &(&1 + cotizacion.total))
    }
  end

  defp acumular({embarque, {:error, motivo}}, acc) do
    %{acc | rechazados: [{embarque.id, motivo} | acc.rechazados]}
  end

  # Los rechazados se fueron pegando al frente: se invierten una sola vez, al final.
  defp cerrar(acc) do
    %{
      cotizados: acc.cotizados,
      rechazados: Enum.reverse(acc.rechazados),
      total: sumar_totales(acc.cotizaciones),
      por_puente: acc.por_puente
    }
  end

  # Recursiva a mano, sin Enum: la lista vacía suma 0; si no, el total de la primera
  # más la suma del resto.
  defp sumar_totales([]), do: 0
  defp sumar_totales([cotizacion | resto]), do: cotizacion.total + sumar_totales(resto)

  # Una cláusula por motivo, en el orden del enunciado: la primera que encaja, gana.
  defp validar(%{peso_kg: p}, _reglas) when p <= 0, do: {:error, :peso_invalido}
  defp validar(%{distancia_km: d}, _reglas) when d <= 0, do: {:error, :distancia_invalida}
  defp validar(%{tipo: t}, _reglas) when t not in @tipos, do: {:error, :tipo_desconocido}

  defp validar(%{puente: p}, %{cuota_puente: cuotas}) when not is_map_key(cuotas, p) do
    {:error, :puente_desconocido}
  end

  defp validar(%{tipo: :peligrosa, numero_un: nil}, _reglas), do: {:error, :falta_numero_un}
  defp validar(%{tipo: :sobredimensionada, permiso: nil}, _reglas), do: {:error, :falta_permiso}

  # La sobredimensionada no tiene peso máximo: si llegó aquí ya trae permiso y está bien.
  # Tiene que ir antes de la del peso máximo, o también la rechazaría.
  defp validar(%{tipo: :sobredimensionada}, _reglas), do: :ok

  defp validar(%{peso_kg: p}, %{peso_maximo_kg: max}) when p > max do
    {:error, :excede_peso_maximo}
  end

  defp validar(_embarque, _reglas), do: :ok

  # Flete bruto, descuento, flete, cuota del puente, recargo y ajuste al mínimo.
  defp calcular(embarque, reglas) do
    flete_bruto = reglas.tarifa_km * embarque.distancia_km
    descuento = descuento(embarque.peso_kg, flete_bruto, reglas.descuento)
    flete = flete_bruto - descuento
    # El ! es a propósito: validar ya rechazó los puentes que no existen.
    cuota_puente = Map.fetch!(reglas.cuota_puente, embarque.puente)
    # Igual con el tipo: validar ya rechazó los tipos que no existen.
    %{pct: p, fija: fija} = Map.fetch!(reglas.recargo, embarque.tipo)
    recargo = pct(base_recargo(reglas.base_recargo, flete, cuota_puente), p) + fija
    sin_minimo = flete + cuota_puente + recargo
    total = max(sin_minimo, reglas.minimo)

    %{
      flete_bruto: flete_bruto,
      descuento: descuento,
      flete: flete,
      cuota_puente: cuota_puente,
      recargo: recargo,
      ajuste_minimo: total - sin_minimo,
      total: total
    }
  end

  # Sobre qué monto se cobra el porcentaje del recargo: una cláusula por base.
  defp base_recargo(:flete, flete, _cuota_puente), do: flete
  defp base_recargo(:subtotal, flete, cuota_puente), do: flete + cuota_puente

  # El criterio decide si el peso exacto del umbral lleva descuento: una cláusula por criterio.
  defp descuento(peso, flete_bruto, %{criterio: :a_partir_de, umbral_kg: u, pct: p})
       when peso >= u,
       do: pct(flete_bruto, p)

  defp descuento(peso, flete_bruto, %{criterio: :mas_de, umbral_kg: u, pct: p}) when peso > u,
    do: pct(flete_bruto, p)

  defp descuento(_peso, _flete_bruto, _descuento), do: 0

  # Un porcentaje, redondeado al centavo, las mitades hacia arriba.
  defp pct(monto, p), do: div(monto * p + 50, 100)
end
