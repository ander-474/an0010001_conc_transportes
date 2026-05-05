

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
        descripcion

FROM {zn_r}.{comprobantes}
WHERE fecha_proceso > {fecha_revisar}
