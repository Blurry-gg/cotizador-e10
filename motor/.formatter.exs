# Used by "mix format"
#
# test/lote_test.exs es la prueba de aceptación del docente: se copia sin editar,
# así que queda fuera del formateador para no tener que cambiarle ni un espacio.
[
  inputs:
    Enum.flat_map(
      ["{mix,.formatter}.exs", "{config,lib,test}/**/*.{ex,exs}"],
      &Path.wildcard(&1, match_dot: true)
    ) -- ["test/lote_test.exs"]
]
