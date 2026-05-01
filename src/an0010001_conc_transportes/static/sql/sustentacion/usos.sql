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
-- TODO: Se deb colocar las particiones

WITH ACH AS(
    SELECT 
        'MATFFTRHUS' AS origen,
        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        {fecha_contable_pereira} AS fecha_contable,
        TREHUSIDC AS documento,
        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx, -- es el código de la empresa de transporte
        TREHUSMT AS valor,
        'PAGO A EMPRESAS DE TRANSPORTES'  AS descripcion
    FROM {zn_sp}.{usos} 
    WHERE TRHUSCBC = 'P15'
        AND TREHUFEP = {fecha_pereira}
    ),

BANCO AS(
    SELECT
        'MATFFTRUS' AS origen,
        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        CASE WHEN TRHUSCBC = 'B15' THEN {fecha_contable_bogota} ELSE {fecha_otras} END as fecha_contable,
        TREHUSIDC AS documento,
        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx, -- es el código de la empresa de transporte
        TREHUSMT AS valor,
        CASE WHEN TRHUSCBC = 'B15' THEN 'PAGO A EMPRESAS DE TRANSPORTES'
            WHEN TRHUSCBC IN ('M15','T15') THEN 'ABONO A EMPRESAS DE TRANSPORTES'
        END AS descripcion
    FROM {zn_sp}.{usos} 
    WHERE TRHUSCBC IN ('B15','M15','T15')
        AND TREHUFEP = {fecha_otras}
),

INFO_COMPLETA AS(
    SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM ACH
    UNION ALL
    SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM BANCO
),

MDM_INFO AS (
    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        A.documento, 
        C.nombre_o_razon_social AS nombre,
        B.TRNROCTA AS nro_cuenta,
        B.TRTPOCTA as tipo_cuenta,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion
        
    FROM INFO_COMPLETA AS A
    LEFT JOIN {zn_sp}.{mae} AS B ON A.tarjeta_transporte = B.TRNROTJT
                                AND A.codigo_trx = B.TRCODEMP
    LEFT JOIN {zn_rf}.{datos_generales} AS C ON A.documento = C.numero_id
)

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
         descripcion,
 FROM MDM_INFO; 















------------------------------------------------------------
-- DROP TABLE IF EXISTS {zn_p}.{usos}_{fecha_num};

-- CREATE TABLE {zn_p}.{usos}_{fecha_num} PARTITIONED BY (ingestion_year INT, ingestion_month INT) STORED AS PARQUET AS 
--     SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, nombre, nro_cuenta, tipo_cuenta, tarjeta_transporte, codigo_trx, valor, descripcion,
--         {year} AS ingestion_year,
--         {month} AS ingestion_month,
--         {day} AS ingestion_day
--     FROM MDM_INFO AS A;

-- COMPUTE STATS {zn_p}.{usos}_{fecha_num};
-------------------------------------------------------------

-- DROP TABLE IF EXISTS {zn_p}.{doc_ceros};

-- CREATE TABLE {zn_p}.{doc_ceros} PARTITIONED BY (ingestion_year INT, ingestion_month INT) STORED AS PARQUET AS 
--     SELECT 
--         A.origen, 
--         A.fecha_proceso, 
--         A.fecha_trx, 
--         A.fecha_contable,
--         C.TJNRODOC AS documento,
--         A.tarjeta_transporte, 
--         A.codigo_trx, 
--         A.valor, 
--         A.descripcion,
--         RIGHT(B.TRMORTB, 10) AS tarjeta_banco,
--         {year} AS ingestion_year,
--         {month} AS ingestion_month,
--         {day} AS ingestion_day
--     FROM INFO_COMPLETA AS A
--     LEFT JOIN {zn_sp}.{mor} AS B ON A.tarjeta_transporte = B.TRMORTT
--     LEFT JOIN {zn_sc}.{tarj} AS C ON RIGHT(B.TRMORTB, 10) = C.TJNROTRJ
--     WHERE A.documento = 0 OR A.documento IS NULL;

-- COMPUTE STATS {zn_p}.{doc_ceros};






