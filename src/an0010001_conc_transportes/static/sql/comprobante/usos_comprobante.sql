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
        TREHUSIDC AS documento,
        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx, -- es el código de la empresa de transporte
        TREHUSMT AS valor,
        'PAGO A EMPRESAS DE TRANSPORTES'  AS descripcion
    FROM {zn_sp}.{usos} 
    WHERE TRHUSCBC = 'B15'
        AND TREHUFEP = {fecha_bogota}
    ),

BANCO AS(
    SELECT
        'MATFFTRUS' AS origen,
        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        TREHUSIDC AS documento,
        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx, -- es el código de la empresa de transporte
        TREHUSMT AS valor,
        CASE WHEN TRHUSCBC = 'B15' THEN 'PAGO A EMPRESAS DE TRANSPORTES'
            WHEN TRHUSCBC IN ('M15','T15') THEN 'ABONO A EMPRESAS DE TRANSPORTES'
        END AS descripcion
    FROM {zn_sp}.{usos} 
    WHERE TRHUSCBC IN ('P15','M15','T15')
        AND TREHUFEP = {fecha_otras}
),

INFO_COMPLETA AS(
    SELECT origen, fecha_proceso, fecha_trx, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM ACH
    UNION ALL
    SELECT origen, fecha_proceso, fecha_trx, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM BANCO
),

MDM_INFO AS (
    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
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
         documento, 
         nombre, 
         nro_cuenta, 
         tipo_cuenta,
         tarjeta_transporte,
         codigo_trx,
         valor,
         descripcion
FROM MDM_INFO; 
