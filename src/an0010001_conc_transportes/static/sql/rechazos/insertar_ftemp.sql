

INSERT INTO {zn_r}.{acroni}_p_g PARTITION (ingestion_year = {year}, ingestion_month = {month})(
SELECT
    {fecha_fuera_temporalidad} AS fecha,
    'FECHA_FUERA_TEMPORALIDAD' AS tipo_fecha,
    {registro} AS registro,
    {day} AS ingestion_day,
    );

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_p_g PARTITION (ingestion_year = {year}, ingestion_month = {month});