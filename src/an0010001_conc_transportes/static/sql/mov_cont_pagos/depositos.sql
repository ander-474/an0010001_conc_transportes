SELECT
    fecha_proceso AS fecha,
    descripcion,
    CASE WHEN origen = 'dtrnp' THEN 2
         WHEN origen = 'dreco' THEN 1
    END AS naturaleza,
    SUM(valor) AS valor
    FROM {zn_r}.{acroni}_depositos
    WHERE ingestion_year IN {year_acum}
    AND ingestion_month IN {month_acum}
    AND ingestion_day IN {day_acum}
    group by fecha, descripcion, naturaleza