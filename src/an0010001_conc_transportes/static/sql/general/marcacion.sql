
WITH USOS_AGRUPADO AS (
    SELECT 
            origen, 
            fecha_proceso, 
            documento, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx,
            fecha_trx,
            GROUP_CONCAT(
                        CONCAT(
                            LEFT(fecha_trx, 8), ' ',
                            SUBSTR(fecha_trx,9,2), ':',
                            SUBSTR(fecha_trx,11,2), ':',
                            SUBSTR(fecha_trx,13,2),
                            ' ($',
                            CAST(valor AS STRING),
                            ')'
                        ),
                        ' | '
                    ) AS detalle_horas,
            SUM(valor) AS valor
    FROM {zn_r}.{comprobantes}
    WHERE ingestion_year = '{year}'
    AND ingestion_month = '{month}'
    AND ingestion_day = '{day}'
    GROUP BY origen,
            fecha_proceso,
            documento,
            nro_cuenta,
            fecha_trx,
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx
    ),

    DEPO_AGRUPADOS AS (
        SELECT
        origen,
        fecha_proceso,
        fecha_trx,
        documento,
        nro_cuenta,
        tipo_cuenta,
        SUM(valor) AS valor,
        GROUP_CONCAT(CONCAT(origen, CAST(codigo_trx AS STRING), ':', CAST(valor AS STRING)), ' | ') AS detalle
        FROM {zn_r}.{acroni}_depositos
        WHERE ingestion_year = {year}
        AND ingestion_month = {month}
        AND ingestion_day = {day}
        GROUP BY origen,
        fecha_proceso,
        fecha_trx,
        documento,
        nro_cuenta,
        tipo_cuenta
    ),
    CONCILIAR AS (
                SELECT
                    A.origen,
                    A.fecha_proceso,
                    A.fecha_trx AS fecha_trx,
                    A.documento,
                    A.nro_cuenta,
                    A.tipo_cuenta,
                    A.tarjeta_transporte,
                    A.detalle_horas,
                    A.codigo_trx,
                    IFNULL(A.valor, 0) AS valor_uso,
                    B.origen AS origen_depositos,
                    B.fecha_proceso AS fecha_proceso_depositos,
                    B.fecha_trx AS fecha_trx_depo,
                    B.documento AS documento_depositos,
                    CAST(IFNULL(B.valor, 0) AS DECIMAL(15,2)) AS valor_depositos,
                    B.detalle AS detalle_depositos,
                    CASE WHEN B.origen = 'dreco' AND A.origen IS NULL
                              THEN ABS(IFNULL(B.valor,0))
                            ELSE cast(IFNULL(A.valor,0) - IFNULL(B.valor,0) AS DECIMAL(38,2)) END AS valor_conciliado
                FROM USOS_AGRUPADO AS A
                FULL OUTER JOIN DEPO_AGRUPADOS AS B
                ON A.fecha_trx = B.fecha_trx
                AND A.nro_cuenta = B.nro_cuenta
                AND A.tipo_cuenta = B.tipo_cuenta
            )

INSERT INTO {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month}) (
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
                    valor_uso as valor,
                    origen_depositos,
                    fecha_proceso_depositos,
                    documento_depositos,
                    valor_depositos,
                    detalle_depositos,
                    fecha_trx_depo,
                    valor_conciliado,
                    CASE WHEN valor_conciliado = 0 THEN 'CONCILIADO'
                         ELSE 'NO CONCILIADO'
                    END AS estado_conciliacion,
                    CASE WHEN ((origen = 'MATFFTRHUS' AND codigo_trx IN ('P15', 'B15')) OR valor_conciliado <> 0) THEN 'NO CONCILIADO'
                    ELSE 'CONCILIADO'
                    END AS saldo_cuenta,
                    {day} AS ingestion_day
                FROM CONCILIAR
                WHERE NOT (
                    origen IS NULL
                    AND origen_depositos = 'dtrnp'
                  )
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month});





