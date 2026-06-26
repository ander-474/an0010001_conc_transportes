
INSERT OVERWRITE TABLE {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}')(
SELECT DISTINCT
        origen,
        fecha_proceso,
        fecha_trx,
        fecha_proceso_busqueda,
        documento,
        documento_sin_prefijo,
        nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        tarjeta_banco,
        codigo_trx,
        valor,
        descripcion
FROM {zn_r}.{acroni}_pagos_pendientes_hist -- TODO: Aca toca cambiar sin el hist cuando se vaya a hacer con la zona de resultados real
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
COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year='{year}', ingestion_month='{month}', ingestion_day='{day}');