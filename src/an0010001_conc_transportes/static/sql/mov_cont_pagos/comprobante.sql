SELECT
    fecha, 
    descripcion,
    1 as naturaleza,
    sum(valor) as valor
FROM {zn_r}.{comprobante_manual}
WHERE {part_acumulados}
GROUP BY fecha, descripcion