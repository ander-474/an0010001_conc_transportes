SELECT
    MIN(fecha_aut) AS fecha_revisar
FROM {zn_r}.{acroni}_maestro_comprobantes
WHERE fecha_aut IS NOT NULL 
    AND fecha_manual IS NULL
    AND {3_meses_partiton}