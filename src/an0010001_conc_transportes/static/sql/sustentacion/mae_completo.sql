MAE_COMPLETO AS(
    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        A.documento, 
        A.nombre,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion,
        {year} AS ingestion_year,
        {month} AS ingestion_month,
        {day} AS ingestion_day
    FROM {zn_p}.conc_transporte_usos_{fecha_num} AS A
    LEFT JOIN {zn_sp}.{mae} AS B ON A.documento = B.TRNRODOC
                                AND A.codigo_trx = B.TRCODEMP
    WHERE (A.nro_cuenta IS NULL AND A.tipo_cuenta IS NULL) OR
          (A.nro_cuenta = 0 AND A.tipo_cuenta = 0)
)

---------------------------------------



INSERT OVERWRITE TABLE {zn_p}.conc_transporte_usos_{fecha_num} 
    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        A.documento, 
        A.nombre,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion,
        {year} AS ingestion_year,
        {month} AS ingestion_month,
        {day} AS ingestion_day
    FROM MAE_COMPLETO AS A;


---------------------------------------------------------------