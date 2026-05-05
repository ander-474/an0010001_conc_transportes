

SELECT 'dtrnp' AS origen,
        A.DTPSDT AS fecha_proceso, 
        A.DTDATE AS fecha_trx,
        'N/A' AS fecha_contable,
        D.numero_id AS documento,
        D.nombre_o_razon_social AS nombre,
        A.dtacct AS nro_cuenta,
        A.dttapc AS tipo_cuenta,
        'N/A' AS tarjeta_transporte,
        A.dttxcd AS codigo_trx,
        CASE WHEN A.dttxcd = 6071 THEN "CR"
             WHEN A.dttxcd = 6072 THEN "DB"
             WHEN A.dttxcd = 5784 THEN "CR"
             WHEN A.dttxcd = 6075 THEN "CR"
             WHEN A.dttxcd = 5785 THEN "DB"
        END AS naturaleza,
        A.dtpodn AS nro_rastreo,
        A.dtamt AS valor,
        CASE WHEN A.dttxcd = 6071 THEN "COBRO VIAJE TRANSPORTE MASIVO"
             WHEN A.dttxcd = 6072 THEN "REV COBRO VIAJE TRANSPORTE MASIVO"
             WHEN A.dttxcd = 5784 THEN "COBRO VIAJE DE TRANSPORTES"
             WHEN A.dttxcd = 6075 THEN "COBRO VIAJE TRANSPORTE MASIVO CX"
             WHEN A.dttxcd = 5785 THEN "REV COBRO VIAJE DE TRANSPORTES"
        END AS descripcion,
        'N/A' AS serie_tarjeta
        FROM {zn_sp}.{dtrnp} AS A
        LEFT JOIN {zn_rf}.{relacion_c_p} AS B ON A.dtacct = B.num_prod
        LEFT JOIN {zn_rf}.{llavero} AS C ON B.llave_sistema = C.llave_fuente
        LEFT JOIN {zn_rf}.{datos_generales} AS D ON C.llave_mdm = D.llave_mdm
        WHERE A.dttxcd IN (6071, 6072, 5784, 6075, 5785)
        AND A.DTPSDT = {fecha_ayer}
        AND A.dtamt <> 0;




/*
    CASE 
dttxcd = 6071; "CR" 
dttxcd = 6072; "DB" 
dttxcd = 5784; "CR" 
dttxcd = 6075; "CR" 
dttxcd = 5785; "DB"

6071	COBRO VIAJE TRANSPORTE MASIVO           
6072	REV COBRO VIAJE TRANSPORTE MASIVO       
5784	COBRO VIAJE DE TRANSPORTES              
6075	COBRO VIAJE TRANSPORTE MASIVO CX

*/