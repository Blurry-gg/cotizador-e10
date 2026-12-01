-- consulta 1
-- Una fila por puente: cuantas cotizaciones validas tiene y cuantos centavos suman.
-- Solo cuentan las filas con total; los rechazados traen total en NULL.
SELECT puente, COUNT(*), SUM(total_centavos)
FROM embarques
WHERE total_centavos IS NOT NULL
GROUP BY puente
ORDER BY puente;

-- consulta 2
-- Los rechazados, con su motivo, en orden de llegada.
SELECT id, motivo
FROM embarques
WHERE motivo IS NOT NULL
ORDER BY orden;

-- consulta 3
-- Las cargas peligrosas que no traen numero UN, en orden de llegada.
SELECT id
FROM embarques
WHERE tipo = 'peligrosa' AND numero_un IS NULL
ORDER BY orden;
