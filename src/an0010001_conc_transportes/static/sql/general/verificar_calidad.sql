SELECT 
            origen, 
            fecha_proceso, 
            fecha_trx, 
            fecha_contable, 
            documento, 
            nombre, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx,
            valor,
            descripcion,
            ingestion_year,
            ingestion_month,
            ingestion_day
        FROM {zn_r}.{tbl_calidad}
WHERE (documento = '0' or documento = NULL) OR
    (nro_cuenta = '0' or nro_cuenta = NULL) OR
    (nombre = '0' or nombre = NULL)
     AND
    {ingestion};
