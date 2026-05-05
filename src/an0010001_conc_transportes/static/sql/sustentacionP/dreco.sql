


SELECT 'dreco' AS origen,
        A.drefee AS fecha_proceso, 
        A.drefev AS fecha_trx,
        'N/A' AS fecha_contable,
        D.numero_id AS documento,
        D.nombre_o_razon_social AS nombre,
        A.drenct AS nro_cuenta,
        A.drecap AS tipo_cuenta,
        'N/A' AS tarjeta_transporte,
        A.drectr AS codigo_trx,
        'DB' AS naturaleza,
        'N/A' AS nro_rastreo,
        A.drevlr AS valor,
        'N/A' AS descripcion,
        'N/A' AS serie_tarjeta
        FROM {zn_sp}.{dreco}
        LEFT JOIN {zn_rf}.{relacion_c_p} AS B ON A.drenct = B.num_prod
        LEFT JOIN {zn_rf}.{llavero} AS C ON B.llave_sistema = C.llave_fuente
        LEFT JOIN {zn_rf}.{datos_generales} AS D ON C.llave_mdm = D.llave_mdm
        WHERE A.drectr IN (2741, 932)
            AND A.drefee = {fecha_ayer}