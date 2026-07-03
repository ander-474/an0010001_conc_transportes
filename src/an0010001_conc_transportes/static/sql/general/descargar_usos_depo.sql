SELECT origen,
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
        descripcion,
        ingestion_year as year,
        ingestion_month as month,
        ingestion_day as day
FROM {zn_p}.{acroni}_usos_depo
where ingestion_year={year} 
and ingestion_month={month} 
and ingestion_day={day};