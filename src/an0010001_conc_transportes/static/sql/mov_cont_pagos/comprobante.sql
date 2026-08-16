SELECT
    fecha_manual, 
    descripcion,
    1 as naturaleza,
    sum(valor) as valor
FROM {zn_r}.{maestro_comprobantes}
WHERE fecha_manual IN {lista_fechas}
{3_meses_partiton}
GROUP BY fecha_manual, descripcion