with t1 as (
        select fecha_ejecucion
        from {zn_r}.{acroni}_pagos_conciliados_hist
        where year={year} 
        and month={month} 
        and day={day}
        order by fecha_ejecucion desc
        limit 1
    )


INSERT OVERWRITE TABLE {zn_r}.{acroni}_pagos_conciliados_hist PARTITION (year={year}, month={month}, day={day}) (
    select 
        ingestion_year,
        ingestion_month,
        ingestion_day,
        t1.fecha_ejecucion,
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
        llave_conciliacion,
        tipo_match,
        peso_llave,
        hash_grupo,
        tipos_trx_grupo
    from {zn_r}.{acroni}_pagos_conciliados_hist t2
    inner join t1 
    on t2.fecha_ejecucion = t1.fecha_ejecucion
    where t2.year={year} 
    and t2.month={month} 
    and t2.day={day}
)