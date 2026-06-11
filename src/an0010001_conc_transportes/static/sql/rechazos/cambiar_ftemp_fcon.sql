


INSERT INTO {zn_r}.{acroni}_p_g PARTITION (ingestion_year = {year}, ingestion_month = {month})(
SELECT
    fecha,
    'FECHA_CONSULTA' AS tipo_fecha,
    {registro} AS registro,
    {day} AS ingestion_day,
    
FROM {zn_r}.{acroni}_p_g
WHERE tipo_fecha = 'FECHA_FUERA_TEMPORALIDAD' AND
ingestion_month IN {ingestion_month} AND
ingestion_year {ingestion_year}
ORDER BY fecha DESC
LIMIT 1);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_p_g PARTITION (ingestion_year = {year}, ingestion_month = {month});