
WITH USOS_AGRUPADO AS (
    SELECT 
            origen, 
            fecha_proceso,
            CASE 
                WHEN codigo_trx = 'B15' 
                THEN CAST(FROM_TIMESTAMP(DAYS_SUB(TO_TIMESTAMP(fecha_proceso , 'yyyyMMdd'), 1), 'yyyyMMdd') AS STRING)
                ELSE fecha_proceso 
            END AS fecha_proceso_busqueda, 
            MAX(IFNULL(documento,'0')) AS documento, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx,
            LEFT(MAX(fecha_trx), 8) AS fecha_trx,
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
            nro_cuenta,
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
                   COALESCE(B.origen, C.origen, D.origen, E.origen) AS origen_depositos,
                   COALESCE(B.fecha_proceso, C.fecha_proceso, D.fecha_proceso, E.fecha_proceso) AS fecha_proceso_depositos,
                   COALESCE(B.fecha_trx, C.fecha_trx, D.fecha_trx, E.fecha_trx ) AS fecha_trx_depo,
                   COALESCE(B.documento, C.documento, D.documento, E.documento) AS documento_depositos,
                   CAST(COALESCE(B.valor, C.valor, D.valor,E.valor, 0) AS DECIMAL(15,2)) AS valor_depositos,
                   COALESCE(B.detalle, C.detalle, D.detalle, E.detalle) AS detalle_depositos,
                    CASE 
                        WHEN COALESCE(B.origen, C.origen, D.origen) = 'dreco' AND A.origen IS NULL
                            THEN ABS(COALESCE(B.valor, C.valor, D.valor, 0))
                        WHEN COALESCE(B.origen, C.origen, D.origen) = 'dtrnp' AND A.origen IS NULL
                            THEN 0
                        ELSE CAST((IFNULL(A.valor,0) - COALESCE(B.valor, C.valor, D.valor, 0)) AS DECIMAL(38,2)) 
                    END AS valor_conciliado
                FROM USOS_AGRUPADO AS A
                -- 1. Intento por Cuenta + Fecha Transacción
                LEFT JOIN DEPO_AGRUPADOS AS B
                    ON A.fecha_trx = B.fecha_trx
                    AND A.nro_cuenta = B.nro_cuenta
                    AND A.tipo_cuenta = B.tipo_cuenta
                -- 2. Intento por Cuenta + Fecha Proceso (Si B falló)
                LEFT JOIN DEPO_AGRUPADOS AS C
                    ON A.fecha_proceso_busqueda= C.fecha_proceso
                    AND A.nro_cuenta = C.nro_cuenta
                    AND A.tipo_cuenta = C.tipo_cuenta
                    AND B.origen IS NULL
                -- 3. Intento por DOCUMENTO (Si A.nro_cuenta es NULL o no encontró en B y C)
                LEFT JOIN DEPO_AGRUPADOS AS D
                    ON A.documento = D.documento
                    AND A.fecha_proceso = D.fecha_proceso -- Importante para no traer documentos de otros días
                    AND B.origen IS NULL 
                    AND C.origen IS NULL
                    AND (A.nro_cuenta IS NULL OR A.nro_cuenta = '')
                LEFT JOIN DEPO_AGRUPADOS E
                    ON A.documento RLIKE'^(500|600)'
                    AND SUBSTR(A.documento,4) = E.documento
                    AND A.fecha_proceso = E.fecha_proceso
                    AND B.origen IS NULL
                    AND C.origen IS NULL
                    AND D.origen IS NULL
                    AND (A.nro_cuenta IS NULL OR A.nro_cuenta = '')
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
                    valor_conciliado,
                    fecha_trx_depo,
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





