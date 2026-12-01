% Reglas del cotizador del equipo E10, en Prolog.
% El programa no trae ningun numero de la variante: todo sale de los hechos de variante.pl.
% Un embarque es  embarque(Id, PesoKg, DistanciaKm, Tipo, Puente, NumeroUn, Permiso)
% y "no trae" se escribe con el atomo none.
:- consult(variante).

% cotizar(+Embarque, -Resultado): error(Id, Motivo) con el primer motivo, o ok(Id, Cotizacion).
% Es el with del motor: validar y, solo si no hay ningun motivo, calcular.
cotizar(E, error(Id, Motivo)) :- E = embarque(Id, _, _, _, _, _, _), once(rechazo(E, Motivo)), !.
cotizar(E, ok(Id, C)) :- E = embarque(Id, _, _, _, _, _, _), \+ rechazo(E, _), calcular(E, C).

% rechazo(+Embarque, -Motivo): una clausula por motivo, en el orden del enunciado.
rechazo(embarque(_, Peso, _, _, _, _, _), peso_invalido) :- Peso =< 0.
rechazo(embarque(_, _, Dist, _, _, _, _), distancia_invalida) :- Dist =< 0.
% Un tipo existe si tiene recargo en la variante; un puente, si tiene cuota.
rechazo(embarque(_, _, _, Tipo, _, _, _), tipo_desconocido) :- \+ recargo(Tipo, _, _).
rechazo(embarque(_, _, _, _, Puente, _, _), puente_desconocido) :- \+ cuota_puente(Puente, _).
% Sin cuerpo: el patron de la cabeza lo dice todo.
rechazo(embarque(_, _, _, peligrosa, _, none, _), falta_numero_un).
rechazo(embarque(_, _, _, sobredimensionada, _, _, none), falta_permiso).
% La sobredimensionada no tiene peso maximo: esta clausula la excluye ella misma.
rechazo(embarque(_, Peso, _, Tipo, _, _, _), excede_peso_maximo) :-
    Tipo \== sobredimensionada,
    peso_maximo(Max),
    Peso > Max.

% calcular(+Embarque, -Cotizacion)
% cotizacion(FleteBruto, Descuento, Flete, CuotaPuente, Recargo, AjusteMinimo, Total)
% El orden de las metas es el orden en que se calcula: cada is necesita sus variables ya ligadas.
calcular(embarque(_, Peso, Dist, Tipo, Puente, _, _),
         cotizacion(Bruto, Desc, Flete, Cuota, Recargo, Ajuste, Total)) :-
    tarifa_km(Tarifa),
    Bruto is Dist * Tarifa,
    monto_descuento(Peso, Bruto, Desc),
    Flete is Bruto - Desc,
    cuota_puente(Puente, Cuota),
    monto_recargo(Tipo, Flete, Cuota, Recargo),
    SinMinimo is Flete + Cuota + Recargo,
    minimo(Min),
    Total is max(SinMinimo, Min),
    Ajuste is Total - SinMinimo.

% Un porcentaje, redondeado al centavo, las mitades hacia arriba.
pct(Monto, P, R) :- R is (Monto * P + 50) // 100.

% El criterio decide si el peso exacto del umbral lleva descuento: una clausula por criterio.
aplica_descuento(Peso) :- descuento(Umbral, _, a_partir_de), Peso >= Umbral.
aplica_descuento(Peso) :- descuento(Umbral, _, mas_de), Peso > Umbral.

% El corte evita una segunda respuesta con descuento 0 cuando el descuento si aplico.
monto_descuento(Peso, Bruto, D) :- aplica_descuento(Peso), !, descuento(_, P, _), pct(Bruto, P, D).
monto_descuento(_, _, 0).

% El recargo es un porcentaje de la base mas la cuota fija del tipo.
monto_recargo(Tipo, Flete, Cuota, Recargo) :-
    recargo(Tipo, P, Fija),
    base_recargo(Modo),
    base(Modo, Flete, Cuota, Base),
    pct(Base, P, R0),
    Recargo is R0 + Fija.

% Sobre que monto se cobra el porcentaje: una clausula por base.
base(flete, Flete, _, Flete).
base(subtotal, Flete, Cuota, Base) :- Base is Flete + Cuota.

% resumen(+Embarques, -resumen(Cotizados, Rechazados, Total, PorPuente))
% maplist cotiza cada embarque (el Enum.map); los recorridos son recursivos a mano.
resumen(Embarques, resumen(N, Rechazados, Total, PorPuente)) :-
    maplist(cotizar, Embarques, Resultados),
    cotizados(Resultados, N),
    rechazados(Resultados, Rechazados),
    total(Resultados, Total),
    % Los puentes salen de la variante: siempre estan todos, aunque alguno sume 0.
    findall(P-S, (cuota_puente(P, _), suma_puente(Embarques, Resultados, P, S)), PorPuente).

% cotizados(+Resultados, -N): cuantos se cotizaron. Caso base: la lista vacia tiene 0.
cotizados([], 0).
cotizados([ok(_, _) | R], N) :- cotizados(R, N0), N is N0 + 1.
cotizados([error(_, _) | R], N) :- cotizados(R, N).

% rechazados(+Resultados, -Lista): Id-Motivo en el orden en que llegaron.
% Se construye en la cabeza, asi que no hay nada que invertir.
rechazados([], []).
rechazados([error(Id, M) | R], [Id-M | L]) :- rechazados(R, L).
rechazados([ok(_, _) | R], L) :- rechazados(R, L).

% total(+Resultados, -Total): suma el total de cada cotizacion. Caso base: 0.
total([], 0).
total([ok(_, cotizacion(_, _, _, _, _, _, T)) | R], Total) :- total(R, T0), Total is T0 + T.
total([error(_, _) | R], Total) :- total(R, Total).

% suma_puente(+Embarques, +Resultados, +Puente, -Suma): recorre las dos listas a la vez
% y suma los totales cotizados de los embarques que cruzan por Puente.
suma_puente([], [], _, 0).
suma_puente([embarque(_, _, _, _, P, _, _) | Es], [ok(_, cotizacion(_, _, _, _, _, _, T)) | Rs], P, S) :-
    !,
    suma_puente(Es, Rs, P, S0),
    S is S0 + T.
suma_puente([_ | Es], [_ | Rs], P, S) :- suma_puente(Es, Rs, P, S).
