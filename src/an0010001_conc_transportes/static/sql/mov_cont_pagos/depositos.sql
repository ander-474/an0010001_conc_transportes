SELECT
    fecha_proceso AS fecha,
    descripcion,
    CASE WHEN origen = 'dtrnp' THEN 2
         WHEN origen = 'dreco' THEN 1
    END AS naturaleza,
    SUM(valor) AS valor
    FROM {zn_r}.{acroni}_depositos
    WHERE {dias_acumulados}
    group by fecha, descripcion, naturaleza