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


WITH USOS_BASE AS (

    SELECT
        ROW_NUMBER() OVER (
            ORDER BY
                origen,
                fecha_proceso,
                fecha_trx,
                documento,
                nro_cuenta,
                tipo_cuenta,
                tarjeta_transporte,
                detalle_horas,
                codigo_trx,
                valor,
                fecha_proceso_busqueda
        ) AS id_uso,

        origen,
        fecha_proceso,
        fecha_trx,
        documento,
        CAST(documento AS STRING) AS documento_str,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        detalle_horas,
        codigo_trx,
        valor AS valor_uso,
        fecha_proceso_busqueda

    FROM {zn_p}.{acroni}_usos_agrupados

    WHERE ingestion_year = {year}
      AND ingestion_month = {month}
      AND ingestion_day = {day}

),

FECHAS_INTERES AS (

    SELECT fecha_proceso AS fecha
    FROM USOS_BASE

    UNION

    SELECT fecha_proceso_busqueda AS fecha
    FROM USOS_BASE

    UNION

    SELECT fecha_trx AS fecha
    FROM USOS_BASE

),

DEPOSITOS_BASE AS (

    SELECT
        ROW_NUMBER() OVER (
            ORDER BY
                origen,
                fecha_proceso,
                fecha_trx,
                documento,
                nro_cuenta,
                tipo_cuenta,
                valor,
                detalle
        ) AS id_deposito,

        origen,
        fecha_proceso,
        fecha_trx,
        documento,
        CAST(documento AS STRING) AS documento_str,
        nro_cuenta,
        tipo_cuenta,
        valor,
        detalle

    FROM (
        SELECT DISTINCT
            D.origen,
            D.fecha_proceso,
            D.fecha_trx,
            D.documento,
            D.nro_cuenta,
            D.tipo_cuenta,
            D.valor,
            D.detalle
        FROM {zn_p}.{acroni}_depo_agrupados D

        LEFT SEMI JOIN FECHAS_INTERES F
            ON D.fecha_proceso = F.fecha
            OR D.fecha_trx = F.fecha
    ) D

),

CANDIDATOS_CUENTA AS (

    SELECT
        A.id_uso,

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
        A.fecha_proceso_busqueda,

        B.id_deposito,
        B.origen AS origen_depositos,
        B.fecha_proceso AS fecha_proceso_depositos,
        B.fecha_trx AS fecha_trx_depo,
        B.documento AS documento_depositos,
        B.valor AS valor_depositos,
        B.detalle AS detalle_depositos,

        1 AS prioridad_match,
        'CUENTA_FECHA_TRX' AS tipo_match

    FROM USOS_BASE A

    INNER JOIN DEPOSITOS_BASE B
        ON A.fecha_trx = B.fecha_trx
        AND A.nro_cuenta = B.nro_cuenta
        AND A.tipo_cuenta = B.tipo_cuenta

    UNION ALL

    SELECT
        A.id_uso,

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
        A.fecha_proceso_busqueda,

        C.id_deposito,
        C.origen AS origen_depositos,
        C.fecha_proceso AS fecha_proceso_depositos,
        C.fecha_trx AS fecha_trx_depo,
        C.documento AS documento_depositos,
        C.valor AS valor_depositos,
        C.detalle AS detalle_depositos,

        2 AS prioridad_match,
        'CUENTA_FECHA_PROCESO' AS tipo_match

    FROM USOS_BASE A

    INNER JOIN DEPOSITOS_BASE C
        ON A.fecha_proceso_busqueda = C.fecha_proceso
        AND A.nro_cuenta = C.nro_cuenta
        AND A.tipo_cuenta = C.tipo_cuenta

    UNION ALL

    SELECT
        A.id_uso,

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
        A.fecha_proceso_busqueda,

        F.id_deposito,
        F.origen AS origen_depositos,
        F.fecha_proceso AS fecha_proceso_depositos,
        F.fecha_trx AS fecha_trx_depo,
        F.documento AS documento_depositos,
        F.valor AS valor_depositos,
        F.detalle AS detalle_depositos,

        3 AS prioridad_match,
        'CUENTA_FECHA_EXACTA' AS tipo_match

    FROM USOS_BASE A

    INNER JOIN DEPOSITOS_BASE F
        ON A.fecha_proceso = F.fecha_proceso
        AND A.nro_cuenta = F.nro_cuenta
        AND A.tipo_cuenta = F.tipo_cuenta

),

MATCH_CUENTA_RANKEADO AS (

    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY id_uso
            ORDER BY
                prioridad_match,
                ABS(valor_uso - valor_depositos),
                fecha_proceso_depositos,
                fecha_trx_depo,
                id_deposito
        ) AS rn_match_cuenta

    FROM CANDIDATOS_CUENTA

),

MATCH_CUENTA AS (

    SELECT *
    FROM MATCH_CUENTA_RANKEADO
    WHERE rn_match_cuenta = 1

),

USOS_SIN_MATCH_CUENTA AS (

    SELECT A.*
    FROM USOS_BASE A

    LEFT ANTI JOIN MATCH_CUENTA M
        ON A.id_uso = M.id_uso

),

CANDIDATOS_DOCUMENTO AS (

    SELECT
        A.id_uso,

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
        A.fecha_proceso_busqueda,

        D.id_deposito,
        D.origen AS origen_depositos,
        D.fecha_proceso AS fecha_proceso_depositos,
        D.fecha_trx AS fecha_trx_depo,
        D.documento AS documento_depositos,
        D.valor AS valor_depositos,
        D.detalle AS detalle_depositos,

        4 AS prioridad_match,
        'DOCUMENTO' AS tipo_match

    FROM USOS_SIN_MATCH_CUENTA A

    INNER JOIN DEPOSITOS_BASE D
        ON A.documento = D.documento
        AND (
            A.fecha_proceso = D.fecha_proceso
            OR A.fecha_proceso_busqueda = D.fecha_proceso
        )

    UNION ALL

    SELECT
        A.id_uso,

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
        A.fecha_proceso_busqueda,

        E.id_deposito,
        E.origen AS origen_depositos,
        E.fecha_proceso AS fecha_proceso_depositos,
        E.fecha_trx AS fecha_trx_depo,
        E.documento AS documento_depositos,
        E.valor AS valor_depositos,
        E.detalle AS detalle_depositos,

        5 AS prioridad_match,
        'DOCUMENTO_SIN_PREFIJO' AS tipo_match

    FROM USOS_SIN_MATCH_CUENTA A

    INNER JOIN DEPOSITOS_BASE E
        ON A.documento_str RLIKE '^(500|600|300)'
        AND SUBSTR(A.documento_str, 4) = E.documento_str
        AND (
            A.fecha_proceso = E.fecha_proceso
            OR A.fecha_proceso_busqueda = E.fecha_proceso
        )

),

MATCH_DOCUMENTO_RANKEADO AS (

    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY id_uso
            ORDER BY
                prioridad_match,
                ABS(valor_uso - valor_depositos),
                fecha_proceso_depositos,
                fecha_trx_depo,
                id_deposito
        ) AS rn_match_documento

    FROM CANDIDATOS_DOCUMENTO

),

MATCH_DOCUMENTO AS (

    SELECT *
    FROM MATCH_DOCUMENTO_RANKEADO
    WHERE rn_match_documento = 1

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
    fecha_proceso_depositos,
    fecha_trx_depo,
    documento_depositos,
    COALESCE(valor_depositos, 0) AS valor_depositos,
    detalle_depositos,

    tipo_match

FROM MATCH_CUENTA

UNION ALL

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

    M.origen_depositos,
    M.fecha_proceso_depositos,
    M.fecha_trx_depo,
    M.documento_depositos,
    COALESCE(M.valor_depositos, 0) AS valor_depositos,
    M.detalle_depositos,

    COALESCE(M.tipo_match, 'SIN_MATCH') AS tipo_match

FROM USOS_SIN_MATCH_CUENTA A

LEFT JOIN MATCH_DOCUMENTO M
    ON A.id_uso = M.id_uso;

COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_match_conciliacion
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
);