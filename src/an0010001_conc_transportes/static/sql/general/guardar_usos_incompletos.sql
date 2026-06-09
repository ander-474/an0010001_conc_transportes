





INSERT INTO {zn_r}.{acroni}_mala_calidad PARTITION (ingestion_year = {year}, ingestion_month = {month})(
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
            {day} AS ingestion_day
        FROM {zn_r}.{tbl_calidad}
WHERE (documento = '0' or documento IS NULL) OR
    (nro_cuenta = '0' or nro_cuenta IS NULL) OR
    (nombre = '0' or nombre IS NULL)
     AND
    {ingestion});