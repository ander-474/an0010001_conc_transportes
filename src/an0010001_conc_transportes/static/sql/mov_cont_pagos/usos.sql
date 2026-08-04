SELECT
    CONCAT(CAST(ingestion_year AS STRING), CAST(ingestion_month AS STRING), CAST(ingestion_day AS STRING)) AS fecha,
    descripcion,
    1 as naturaleza,
    SUM(valor) AS valor
FROM {zn_r}.{acroni}_usos_sustentacionP
WHERE {dias_acumulados}
GROUP BY fecha, descripcion