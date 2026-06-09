
INSERT INTO {zn_r}.{comprobantes} PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}')(
SELECT DISTINCT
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
        descripcion
FROM {zn_r}.{comprobantes}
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

);
COMPUTE INCREMENTAL STATS {zn_r}.{comprobantes} PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}');