
---------------------- sacamos los que encontramos para encontrar que no concilia en depositos
WITH MATCH_ENCONTRADOS AS (

    SELECT
        documento_depositos,
        fecha_proceso_depositos
    FROM {zn_p}.{acroni}_match_conciliacion
    WHERE ingestion_year = {year}
      AND ingestion_month = {month}
      AND ingestion_day = {day}
      AND tipo_match <> 'SIN_MATCH'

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

        D.valor AS valor_uso,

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
       --AND D.fecha_proceso = M.fecha_proceso_depositos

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





