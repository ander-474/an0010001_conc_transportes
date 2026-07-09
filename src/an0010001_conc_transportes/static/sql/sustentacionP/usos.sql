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
        trhusidt, 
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
    SELECT origen, trhusidt,  fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM {zn_r}.{acroni}_pagos_cta_banco
    WHERE ingestion_year = {year}
    AND ingestion_month = {month}
    AND ingestion_day = {day}
    UNION 
    SELECT origen, trhusidt,  fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
    FROM BASE
),
TRMOR AS (
    select cast(trmortb as string) as trmortb,
        trmortt
    from s_productos.mat_matlibramd_matfftrmor
    where year = {year_ayer} 
        and month = {month_ayer}
        and ingestion_day = {day_ayer}
    group by 1,2
),
MAE_PRIORIZADA AS (
    SELECT
        cast(TRNROTJB as string) as trnrotjb,
        TRNROTJT,
        cast(TRNRODOC as DECIMAL(13,0)) as trnrodoc,
        TRCODEMP,
        MAX(CONCAT(TRIM(trnombth), ' ', TRIM(trape1th), ' ', TRIM(trape2th))) AS nombre,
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
    GROUP BY trnrotjb, TRNRODOC, TRNROTJT, TRCODEMP
),


MDM_INFO AS (
    SELECT DISTINCT
        A.origen, 
        A.trhusidt,
        CAST(A.fecha_proceso AS STRING) AS fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        CAST(COALESCE(NULLIF(A.documento,0), B.trnrodoc, CAST(C.numero_id as DECIMAL(13,0)), E.tjnrodoc) AS STRING) AS documento, 
        COALESCE(B.nombre, C.nombre_o_razon_social) AS nombre,
        CAST(COALESCE(B.cuenta_activa, B.cuenta_cualquiera, E.cuenta) AS STRING) AS nro_cuenta,
        COALESCE(B.tipo_cta_activa, B.tipo_cta_cualquiera, E.tipo_cuenta) AS tipo_cuenta,
        A.tarjeta_transporte,
        cast(COALESCE(B.trnrotjb, D.trmortb, E.tarjeta) as string) as tarjeta_banco,
        A.codigo_trx, 
        A.valor, 
        A.descripcion
    FROM USOS_COMPLETO AS A
    LEFT JOIN MAE_PRIORIZADA AS B ON TRIM(A.tarjeta_transporte) = TRIM(B.TRNROTJT)
                                AND TRIM(A.codigo_trx) = TRIM(B.TRCODEMP)
    --Validaciones calidad de datos
    LEFT JOIN TRMOR AS D ON A.tarjeta_transporte = LPAD(D.TRMORTT,8,'0')
    LEFT JOIN {zn_p}.tmp_tarj_ctas AS E ON D.trmortb = E.tarjeta
    LEFT JOIN {zn_rf}.{datos_generales} AS C ON CAST(E.tjnrodoc AS STRING) = C.numero_id
                                            AND CAST(E.tjclsdoc AS STRING) = RIGHT(C.tipo_id,1)
                                            AND C.year = {year_mdm} 
                                            AND C.month={month_mdm} 
                                            AND C.day={day_mdm}
                                            AND C.desc_estado_cliente = 'ACTIVO'
                                            AND c.numero_id IS NOT NULL

)

INSERT OVERWRITE TABLE {zn_r}.{acroni}_usos_sustentacionP PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (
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
            tarjeta_banco,
            codigo_trx,
            valor,
            descripcion
    FROM MDM_INFO
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_usos_sustentacionP PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day});
