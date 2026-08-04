

SELECT
    fecha_contable AS fecha,
    descripcion,
    naturaleza,
    SUM(valor) AS valor
FROM {zn_r}.{acroni}_contabilidad
--particiones:
where ingestion_year IN {year_acum} 
and ingestion_month IN {month_acum} 
and ingestion_day IN {day_acum} -- ! Falta hacer que los acumualados se impriman con parentesis
and nro_cuenta = 279505328
GROUP BY fecha_contable, nro_cuenta, record, descripcion, naturaleza