INSERT OVERWRITE TABLE {zn_r}.{acroni}_maestro_comprobantes PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (
    SELECT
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
        descripcion,
        '{fecha_num}' AS fecha_aut,
        NULL AS fecha_manual,
        NULL AS fecha_cargue
    FROM {zn_r}.{acroni}_pagos_pendientes_hist
    WHERE year={year} AND month={month} AND day={day}
)