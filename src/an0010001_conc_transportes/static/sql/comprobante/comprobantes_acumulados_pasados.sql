
INSERT OVERWRITE TABLE {zn_r}.{acroni}_marcaciones PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}')(
SELECT DISTINCT
        origen,
        fecha_proceso,
        fecha_trx,
        documento,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        detalle_horas,
        codigo_trx,
        valor,
        origen_depositos,
        fecha_proceso_depositos,
        documento_depositos,
        valor_depositos,
        detalle_depositos,
        fecha_trx_depo,
        valor_conciliado,
        estado_conciliacion,
        saldo_cuenta,
        tipo_match
FROM {zn_r}.{acroni}_marcaciones
WHERE CONCAT(
        ingestion_year,
        LPAD(ingestion_month,2,'0'),
        LPAD(ingestion_day,2,'0')
      ) >= '{fecha_revisar}'
        AND CONCAT(
        ingestion_year,
        LPAD(ingestion_month,2,'0'),
        LPAD(ingestion_day,2,'0')
      ) < '{fecha_num}'
        AND ingestion_year = '{year}' --particiones
        AND ingestion_month = '{month}'
        AND estado_conciliacion = 'NO CONCILIADO'

);
COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_marcaciones PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}');