CREATE TABLE IF NOT EXISTS {zn_p}.{acroni}_match_conciliacion (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    documento STRING,
    nro_cuenta STRING,
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    detalle_horas STRING,
    codigo_trx STRING,
    valor_uso DECIMAL(38,2),

    origen_depositos STRING,
    nro_cuenta_depo STRING,
    tipo_cuenta_depo STRING,
    fecha_proceso_depositos STRING,
    fecha_trx_depo STRING,
    documento_depositos STRING,
    valor_depositos DECIMAL(38,2),
    detalle_depositos STRING,

    tipo_match STRING
)
PARTITIONED BY (
    ingestion_year INT,
    ingestion_month INT,
    ingestion_day INT
);

INSERT OVERWRITE TABLE {zn_p}.{acroni}_match_conciliacion
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
)

WITH MATCH_CUENTAS AS (

    SELECT
        A.origen,
        A.fecha_proceso,
        A.fecha_trx,
        A.documento,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte,
        A.detalle_horas,
        A.codigo_trx,
        A.valor AS valor_uso,
        A.fecha_proceso_busqueda,
        COALESCE(B.origen,C.origen,F.origen) AS origen_depositos,
        COALESCE(B.nro_cuenta,C.nro_cuenta,F.nro_cuenta) AS nro_cuenta_depo,
        COALESCE(B.tipo_cuenta,C.tipo_cuenta,F.tipo_cuenta) AS tipo_cuenta_depo,

        COALESCE(
            B.fecha_proceso,
            C.fecha_proceso,
            F.fecha_proceso
        ) AS fecha_proceso_depositos,

        COALESCE(
            B.fecha_trx,
            C.fecha_trx,
            F.fecha_trx
        ) AS fecha_trx_depo,

        COALESCE(
            B.documento,
            C.documento,
            F.documento
        ) AS documento_depositos,

        COALESCE(
            B.valor,
            C.valor,
            F.valor,
            0
        ) AS valor_depositos,

        COALESCE(
            B.detalle,
            C.detalle,
            F.detalle
        ) AS detalle_depositos,

        CASE
            WHEN B.origen IS NOT NULL
                THEN 'CUENTA_FECHA_TRX'
            WHEN C.origen IS NOT NULL
                THEN 'CUENTA_FECHA_PROCESO'
            WHEN F.origen IS NOT NULL
                THEN 'CUENTA_FECHA_EXACTA'
            ELSE NULL
        END AS tipo_match

    FROM {zn_p}.{acroni}_usos_agrupados A

    LEFT JOIN {zn_p}.{acroni}_depo_agrupados B
        ON A.fecha_trx = B.fecha_trx
        AND A.nro_cuenta = B.nro_cuenta
        AND A.tipo_cuenta = B.tipo_cuenta

    LEFT JOIN {zn_p}.{acroni}_depo_agrupados C
        ON A.fecha_proceso_busqueda = C.fecha_proceso
        AND A.nro_cuenta = C.nro_cuenta
        AND A.tipo_cuenta = C.tipo_cuenta
        AND B.origen IS NULL

    LEFT JOIN {zn_p}.{acroni}_depo_agrupados F
        ON A.fecha_proceso = F.fecha_proceso
        AND A.nro_cuenta = F.nro_cuenta
        AND A.tipo_cuenta = F.tipo_cuenta
        AND B.origen IS NULL
        AND C.origen IS NULL

    WHERE A.ingestion_year = {year}
      AND A.ingestion_month = {month}
      AND A.ingestion_day = {day}

),

MATCH_DOCUMENTOS AS (

    SELECT
        A.origen,
        A.fecha_proceso,
        A.fecha_trx,
        A.documento,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte,
        A.detalle_horas,
        A.codigo_trx,
        A.valor_uso,

        COALESCE(D.origen,E.origen) AS origen_depositos,
        COALESCE(D.nro_cuenta,E.nro_cuenta) AS nro_cuenta_depo,
        COALESCE(D.tipo_cuenta,E.tipo_cuenta) AS tipo_cuenta_depo,

        COALESCE(
            D.fecha_proceso,
            E.fecha_proceso
        ) AS fecha_proceso_depositos,

        COALESCE(
            D.fecha_trx,
            E.fecha_trx
        ) AS fecha_trx_depo,

        COALESCE(
            D.documento,
            E.documento
        ) AS documento_depositos,

        COALESCE(
            D.valor,
            E.valor,
            0
        ) AS valor_depositos,

        COALESCE(
            D.detalle,
            E.detalle
        ) AS detalle_depositos,

        CASE
            WHEN D.origen IS NOT NULL
                THEN 'DOCUMENTO'
            WHEN E.origen IS NOT NULL
                THEN 'DOCUMENTO_SIN_PREFIJO'
            ELSE 'SIN_MATCH'
        END AS tipo_match

    FROM MATCH_CUENTAS A

    LEFT JOIN {zn_p}.{acroni}_depo_agrupados D
        ON A.documento = D.documento
        AND (A.fecha_proceso = D.fecha_proceso OR A.fecha_proceso_busqueda = D.fecha_proceso)

    LEFT JOIN {zn_p}.{acroni}_depo_agrupados E
        ON CAST(A.documento AS STRING) RLIKE '^(500|600|300)'
        AND SUBSTR(CAST(A.documento AS STRING),4) = CAST(E.documento AS STRING)
        AND (A.fecha_proceso = E.fecha_proceso OR A.fecha_proceso_busqueda = E.fecha_proceso)
        AND D.origen IS NULL

    WHERE A.tipo_match IS NULL

)

SELECT
    origen,
    fecha_proceso,
    fecha_trx,
    documento,
    nro_cuenta,
    tipo_cuenta,
    tarjeta_transporte,
    detalle_horas,
    codigo_trx,
    valor_uso,

    origen_depositos,
    nro_cuenta_depo,
    tipo_cuenta_depo,
    fecha_proceso_depositos,
    fecha_trx_depo,
    documento_depositos,
    valor_depositos,
    detalle_depositos,

    tipo_match

FROM MATCH_CUENTAS
WHERE tipo_match IS NOT NULL

UNION ALL

SELECT
    origen,
    fecha_proceso,
    fecha_trx,
    documento,
    nro_cuenta,
    tipo_cuenta,
    tarjeta_transporte,
    detalle_horas,
    codigo_trx,
    valor_uso,

    origen_depositos,
    nro_cuenta_depo,
    tipo_cuenta_depo,
    fecha_proceso_depositos,
    fecha_trx_depo,
    documento_depositos,
    valor_depositos,
    detalle_depositos,

    tipo_match

FROM MATCH_DOCUMENTOS;
COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_match_conciliacion
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
);