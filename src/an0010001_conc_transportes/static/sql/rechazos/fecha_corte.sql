


SELECT
    fecha,
    tipo_fecha,
    registro,
    ingestion_day,
    ingestion_month,
    ingestion_year
FROM {zn_r}.{acroni}_p_g
WHERE tipo_fecha = 'FECHA_CORTE' AND
ingestion_month = {month} AND
ingestion_year = {year}
ORDER BY fecha DESC
LIMIT 1


