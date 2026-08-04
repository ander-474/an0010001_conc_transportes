SELECT
    fecha, 
    descripcion,
    1 as naturaleza,
    sum(valor) as valor
FROM {zn_r}.{comprobante_manual}
WHERE ingestion_year IN {year_acum}
    AND ingestion_month IN {month_acum}
    AND ingestion_day IN {day_acum}
GROUP BY fecha, descripcion