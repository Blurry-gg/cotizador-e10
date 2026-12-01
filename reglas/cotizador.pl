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

% calcular(+Embarque, -Cotizacion): en ceros hasta la etapa 2, para que las pruebas de
% cotizar fallen por el valor y no porque falte el predicado.
calcular(_, cotizacion(0, 0, 0, 0, 0, 0, 0)).
