% Taller 6 - Unificacion paso a paso
% Completa los tres predicados. Verifica con:  swipl -g run_tests -t halt pruebas.plt
% (o pega este archivo y pruebas.plt en SWISH y consulta  ?- run_tests.)

% requiere(Tipo, Documento): hechos del dominio
requiere(peligrosa, numero_un).
requiere(sobredimensionada, permiso).

% 1. mismo_puente(+E1, +E2): los dos embarques cruzan por el mismo puente.
%    Un embarque es  embarque(Id, PesoKg, Tipo, Puente, Documentos)  y Documentos es una lista.
%    La misma variable P en los dos embarques obliga a que el puente sea el mismo: sin cuerpo.
mismo_puente(embarque(_, _, _, P, _), embarque(_, _, _, P, _)).

% 2. falta(+Embarque, -Doc): el embarque requiere el documento Doc y no lo trae.
%    requiere/2 liga Doc antes del \+, asi el \+ ya no tiene variables libres.
falta(embarque(_, _, Tipo, _, Docs), Doc) :- requiere(Tipo, Doc), \+ member(Doc, Docs).

% 3. aplica_descuento(+PesoKg, +Descuento): Descuento es  descuento(UmbralKg, Pct, Criterio)
%    con Criterio  a_partir_de  (el umbral exacto si cuenta) o  mas_de  (no cuenta).
%    El atomo del criterio en la cabeza elige la clausula; la guarda compara el peso.
aplica_descuento(Peso, descuento(U, _, a_partir_de)) :- Peso >= U.
aplica_descuento(Peso, descuento(U, _, mas_de)) :- Peso > U.
