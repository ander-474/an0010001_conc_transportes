


SELECT
    fecha,
    tipo_fecha,
    registro,
    ingestion_day,
    ingetion_month,
    ingestion_year
FROM {zn_r}.{acroni}_p&g
WHERE tipo_fecha = 'FECHA_CONSULTA' AND
ingestion_month IN {ingestion_month} AND
ingestion_ year {ingestion_year}
ORDER BY fecha DESC
LIMIT 1


