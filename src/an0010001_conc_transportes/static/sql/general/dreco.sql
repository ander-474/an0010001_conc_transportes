-- Autores: jhagalea
-- Descripción: 
-----------------------------------------------------------------------------
---------------------------------- INSUMOS ----------------------------------
-- 
-- 
--------------------------------- RESULTADOS --------------------------------
-- 
-----------------------------------------------------------------------------
-------------------------------- Query Start --------------------------------

INSERT INTO {zn_r}.{acroni}_depositos PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (


SELECT DISTINCT 'dreco' AS origen,
        CAST(A.drefee AS STRING) AS fecha_proceso, 
        CAST(A.drefev AS STRING) AS fecha_trx,
        'N/A' AS fecha_contable,
        D.numero_id AS documento,
        D.nombre_o_razon_social AS nombre,
        CAST(A.drenct AS STRING) AS nro_cuenta,
        A.drecap AS tipo_cuenta,
        'N/A' AS tarjeta_transporte,
        'N/A' AS tarjeta_banco,
        CAST(A.drectr AS STRING) AS codigo_trx,
        'DB' AS naturaleza,
        'N/A' AS nro_rastreo,
        A.drevlr AS valor,
        CASE WHEN A.drectr = 2741 THEN 'AJUSTE DB TRX AGILES DEPOSITOS'
             WHEN A.drectr = 932 THEN 'AJUSTE DB TRX AGILES DEPOSITOS'
             ELSE 'N/A'
        END AS descripcion,
        'N/A' AS serie_tarjeta
        FROM {zn_sp}.{dreco} AS A
        LEFT JOIN {zn_rf}.{relacion_c_p} AS B ON A.drenct = B.num_prod
                                             AND B.year = {year_mdm} 
                                             AND B.month={month_mdm}
                                             AND B.day={day_mdm}
                                             AND (TRIM(B.desc_cod_prod) = 'CUENTA DE AHORROS' OR  TRIM(B.desc_cod_prod) = 'CUENTA CORRIENTE')
                                             AND TRIM(B.desc_tipo_relacion) = 'TITULAR'
        LEFT JOIN {zn_rf}.{llavero} AS C ON B.llave_sistema = CAST(C.llave_fuente AS BIGINT)
                                             AND C.year = {year_mdm} 
                                             AND C.month={month_mdm}
                                             AND C.day={day_mdm}
        LEFT JOIN {zn_rf}.{datos_generales} AS D ON C.llave_mdm = D.llave_mdm
                                                AND D.year = {year_mdm} 
                                                AND D.month={month_mdm}
                                                AND D.day={day_mdm}
        WHERE A.drectr IN (2741, 932)
            AND A.drefee > {fecha_revisa_1} 
            AND A.drefee <= {fecha_ayer}
            AND A.year = {year}
            
    
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_depositos PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day});
