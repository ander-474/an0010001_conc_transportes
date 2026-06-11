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


WITH BASE AS (
    SELECT
        'MATFFTRHUS' AS origen,

        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        CASE
            WHEN TRHUSCBC = 'P15' THEN '{fecha_contable_pereira}'
            WHEN TRHUSCBC = 'B15' THEN '{fecha_contable_bogota}'
            ELSE '{fecha_otras}'
        END AS fecha_contable,

        CASE
            WHEN TREHUSIDC = 0 THEN NULL
            ELSE TREHUSIDC
        END AS documento,

        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx,
        TREHUSMT AS valor,
        'PAGO A EMPRESAS DE TRANSPORTES' AS descripcion

    FROM {zn_sp}.{usos}

    WHERE (
            (
                TRHUSCBC = 'P15'
                AND TREHUFEP = {fecha_pereira}
            )
         OR (
                TRHUSCBC = 'B15'
                AND TREHUFEP = {fecha_otras}
            )
            AND year = {year} AND ingestion_month={month} AND ingestion_day={day} AND ingestion_year={year}
    )
),

USOS_COMPLETO AS (
    SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM {zn_r}.{acroni}_pagos_cta_banco
    WHERE ingestion_year = {year}
    AND ingestion_month = {month}
    AND ingestion_day = {day}
    UNION 
    SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM BASE
),

MAE_PRIORIZADA AS (
    SELECT
        TRNROTJT,
        TRNRODOC,
        TRCODEMP,
        MAX(CONCAT(TRIM(B.trnombth), ' ', TRIM(B.trape1th), ' ', TRIM(B.trape2th))) AS nombre,
        MAX(
            CASE
                WHEN TRIM(TRUSER02) = 'A'
                THEN TRNROCTA
            END
        ) AS cuenta_activa,
        MAX(TRNROCTA) AS cuenta_cualquiera,
        MAX(
            CASE
                WHEN TRIM(TRUSER02) = 'A'
                THEN TRTPOCTA
            END
        ) AS tipo_cta_activa,
        MAX(TRTPOCTA) AS tipo_cta_cualquiera
    FROM {zn_sp}.{mae}
    WHERE year = {year_ayer}
    AND month = {month_ayer}
    AND ingestion_day = {day_ayer}
    GROUP BY TRNRODOC, TRNROTJT, TRCODEMP
),


MDM_INFO AS (
    SELECT DISTINCT
        A.origen, 
        CAST(A.fecha_proceso AS STRING) AS fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        CAST(COALESCE(NULLIF(A.documento,0), E.tjnrodoc) AS STRING) AS documento, 
        COALESCE(CONCAT(TRIM(B.trnombth), ' ', TRIM(B.trape1th), ' ', TRIM(B.trape2th)), C.nombre_o_razon_social) AS nombre,
        CAST(COALESCE(B.cuenta_activa, B.cuenta_cualquiera, B2.cuenta_activa, B2.cuenta_cualquiera) AS STRING) AS nro_cuenta,
        COALESCE(B.tipo_cta_activa, B.tipo_cta_cualquiera, B2.tipo_cta_activa, B2.tipo_cta_cualquiera) AS tipo_cuenta,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion
    FROM USOS_COMPLETO AS A
    LEFT JOIN MAE_PRIORIZADA AS B ON A.tarjeta_transporte = TRIM(B.TRNROTJT)
                                AND A.codigo_trx = B.TRCODEMP
    --Validaciones calidad de datos
    LEFT JOIN {zn_sp}.{mor} AS D ON A.tarjeta_transporte = LPAD(D.TRMORTT,8,'0')
                                AND A.documento IS NULL
                                AND D.year = {year_ayer} AND D.month = {month_ayer} AND D.ingestion_day = {day_ayer}
    LEFT JOIN {zn_sc}.{tarj} AS E ON RIGHT(CAST(D.TRMORTB as string),10) = LPAD(CAST(E.TJNROTRJ AS STRING),10,'0')
                                AND A.documento IS NULL
                                AND E.year = {year_ayer} AND E.month = {month_ayer} AND E.day = {day_ayer}
    LEFT JOIN MAE_PRIORIZADA AS B2 ON A.documento = B2.TRNRODOC
                                    AND A.codigo_trx = B2.TRCODEMP
                                    AND B.TRNROCTA IS NULL

    --sacamos el numero de documento

    LEFT JOIN {zn_rf}.{datos_generales} AS C ON CAST(A.documento AS STRING) = C.numero_id
                                            AND C.year = {year_mdm} 
                                            AND C.month={month_mdm} 
                                            AND C.day={day_mdm}
                                            AND C.desc_estado_cliente = 'ACTIVO'
                                            AND CONCAT(B.trnombth, B.trape1th, B.trape2th) is null
                                            AND c.numero_id IS NOT NULL

)

INSERT INTO {zn_r}.{acroni}_usos_sustentacionP PARTITION(ingestion_year={year}, ingestion_month={month}) (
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
            {day} AS ingestion_day
    FROM MDM_INFO
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_usos_sustentacionP PARTITION(ingestion_year={year}, ingestion_month={month});
