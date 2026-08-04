SELECT
    fecha, 
    descripcion,
    1 as naturaleza,
    sum(valor) as valor
FROM {zn_r}.{comprobante_manual}
WHERE {dias_acumulados}
GROUP BY fecha, descripcion