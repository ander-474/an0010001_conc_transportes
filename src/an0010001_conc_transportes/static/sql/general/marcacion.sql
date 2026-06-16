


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

    COALESCE(B.origen,C.origen,F.origen) AS origen_depositos,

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

WHERE A.ingestion_year={year}
AND A.ingestion_month={month}
AND A.ingestion_day={day}

),
----------------Segundo bloque para encontrar contrapartida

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
AND A.fecha_proceso = D.fecha_proceso

LEFT JOIN {zn_p}.{acroni}_depo_agrupados E
ON CAST(A.documento AS STRING) RLIKE '^(500|600)'
AND SUBSTR(CAST(A.documento AS STRING),4) = CAST(E.documento AS STRING)
AND A.fecha_proceso = E.fecha_proceso
AND D.origen IS NULL

WHERE A.tipo_match IS NULL

),
---------------------- sacamos los que encontramos para encontrar que no concilia en depositos
MATCH_ENCONTRADOS AS (

    SELECT
        documento_depositos,
        fecha_proceso_depositos
    FROM MATCH_CUENTAS
    WHERE tipo_match IS NOT NULL

    UNION DISTINCT

    SELECT
        documento_depositos,
        fecha_proceso_depositos
    FROM MATCH_DOCUMENTOS
    WHERE tipo_match <> 'SIN_MATCH'

),
-------Sacamos lo que esta huerfano en depositos-------
DEPOSITOS_HUERFANOS AS (

    SELECT
        NULL AS origen,
        D.fecha_proceso,
        D.fecha_trx,

        D.documento,

        D.nro_cuenta,
        D.tipo_cuenta,

        NULL AS tarjeta_transporte,
        NULL AS detalle_horas,
        NULL AS codigo_trx,

        CAST(0 AS DECIMAL(15,2)) AS valor_uso,

        D.origen AS origen_depositos,
        D.fecha_proceso AS fecha_proceso_depositos,
        D.fecha_trx AS fecha_trx_depo,
        D.documento AS documento_depositos,
        D.valor AS valor_depositos,
        D.detalle AS detalle_depositos,

        'DEPOSITO_HUERFANO' AS tipo_match

    FROM {zn_p}.{acroni}_depo_agrupados D

    LEFT ANTI JOIN MATCH_ENCONTRADOS M
        ON D.documento = M.documento_depositos
       AND D.fecha_proceso = M.fecha_proceso_depositos

),
-------------------- unimos todo para el resultado final--

RESULTADO_FINAL AS (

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
        fecha_proceso_depositos,
        fecha_trx_depo,
        documento_depositos,
        valor_depositos,
        detalle_depositos,
        tipo_match
    FROM MATCH_DOCUMENTOS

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
        fecha_proceso_depositos,
        fecha_trx_depo,
        documento_depositos,
        valor_depositos,
        detalle_depositos,
        tipo_match
    FROM DEPOSITOS_HUERFANOS

)
INSERT INTO {zn_r}.{acroni}_marcaciones
PARTITION(
    ingestion_year={year},
    ingestion_month={month}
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

    valor_uso AS valor,

    origen_depositos,
    fecha_proceso_depositos,
    documento_depositos,
    valor_depositos,
    detalle_depositos,
    fecha_trx_depo,

    CAST(
        valor_uso - valor_depositos
        AS DECIMAL(38,2)
    ) AS valor_conciliado,

    CASE
        WHEN (valor_uso - valor_depositos) = 0
        THEN 'CONCILIADO'
        ELSE 'NO CONCILIADO'
    END AS estado_conciliacion,

    CASE
        WHEN tipo_match = 'DEPOSITO_HUERFANO'
            THEN 'NO CONCILIADO'

        WHEN (
            origen = 'MATFFTRHUS'
            AND codigo_trx IN ('P15','B15')
        )
            THEN 'NO CONCILIADO'

        WHEN (valor_uso - valor_depositos) <> 0
            THEN 'NO CONCILIADO'

        ELSE 'CONCILIADO'
    END AS saldo_cuenta,

    tipo_match,

    {day} AS ingestion_day

FROM RESULTADO_FINAL;
COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_marcaciones
PARTITION(
    ingestion_year={year},
    ingestion_month={month}
);

























-- INSERT INTO {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month}) (
--                 SELECT
--                     origen,
--                     fecha_proceso,
--                     fecha_trx,
--                     documento,
--                     nro_cuenta,
--                     tipo_cuenta,
--                     tarjeta_transporte,
--                     detalle_horas,
--                     codigo_trx,
--                     valor_uso as valor,
--                     origen_depositos,
--                     fecha_proceso_depositos,
--                     documento_depositos,
--                     valor_depositos,
--                     detalle_depositos,
--                     fecha_trx_depo,
--                     valor_conciliado,
--                     CASE WHEN valor_conciliado = 0 THEN 'CONCILIADO'
--                          ELSE 'NO CONCILIADO'
--                     END AS estado_conciliacion,
--                     CASE WHEN ((origen = 'MATFFTRHUS' AND codigo_trx IN ('P15', 'B15')) OR valor_conciliado <> 0) THEN 'NO CONCILIADO'
--                     ELSE 'CONCILIADO'
--                     END AS saldo_cuenta,
--                     {day} AS ingestion_day
--                 FROM CONCILIAR
--                 WHERE NOT (
--                     origen IS NULL
--                     AND origen_depositos = 'dtrnp'
--                   )
-- );

-- COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month});





