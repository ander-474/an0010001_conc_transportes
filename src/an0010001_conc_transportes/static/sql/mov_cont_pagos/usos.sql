SELECT
    CONCAT(CAST(ingestion_year AS STRING), CAST(ingestion_month AS STRING), CAST(ingestion_day AS STRING)) AS fecha,
    descripcion,
    1 as naturaleza,
    SUM(valor) AS valor
FROM {zn_r}.{acroni}_usos_sustentacionP
WHERE ingestion_year IN {year_acum}
    AND ingestion_month IN {month_acum}
    AND ingestion_day IN {day_acum}
GROUP BY fecha, descripcion