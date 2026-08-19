

SELECT
    fecha_contable AS fecha,
    descripcion,
    naturaleza,
    SUM(valor) AS valor
FROM {zn_r}.{acroni}_contabilidad
--particiones:
WHERE {dias_acumulados} 
and nro_cuenta = 279505328
GROUP BY fecha_contable, descripcion, naturaleza