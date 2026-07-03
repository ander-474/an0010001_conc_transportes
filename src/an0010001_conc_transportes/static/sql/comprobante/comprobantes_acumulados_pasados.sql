
INSERT INTO {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year={year}, ingestion_month={month}, ingestion_day={day})(
SELECT  cast(origen as string) as origen,
        cast(fecha_proceso as string) as fecha_proceso,
        cast(fecha_trx as string) as fecha_trx,
        cast(fecha_proceso_busqueda as string) as fecha_proceso_busqueda,
        cast(documento as string) as documento,
        cast(documento_sin_prefijo as string) as documento_sin_prefijo,
        cast(nombre as string) as nombre,
        cast(nro_cuenta as string) as nro_cuenta,
        cast(tipo_cuenta as string) as tipo_cuenta,
        cast(tarjeta_transporte as string) as tarjeta_transporte,
        cast(tarjeta_banco as string) as tarjeta_banco,
        cast(codigo_trx as string) as codigo_trx,
        cast(valor as double) as valor,
        cast(descripcion as string) as descripcion
FROM {zn_r}.{acroni}_pagos_pendientes_hist -- TODO: Aca toca cambiar sin el hist cuando se vaya a hacer con la zona de resultados real
WHERE year*10000+month*100+day > {fecha_revisar}
        AND year*10000+month*100+day < {fecha_num}
        AND year in ({anio}) --particiones
        AND month in ({mes}) --particiones

);
COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year={year}, ingestion_month={month}, ingestion_day={day});