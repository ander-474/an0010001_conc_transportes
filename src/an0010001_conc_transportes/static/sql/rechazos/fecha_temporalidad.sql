


SELECT
    fecha,
    tipo_fecha,
    registro,
    ingestion_day,
    ingestion_month,
    ingestion_year
FROM {zn_r}.{acroni}_p_g
WHERE tipo_fecha = 'FECHA_FUERA_TEMPORALIDAD' AND
ingestion_month IN {ingestion_month} AND
ingestion_year {ingestion_year}
ORDER BY fecha DESC
LIMIT 1


