
WITH USOS_AGRUPADO AS (
SELECT 
            origen, 
            fecha_proceso, 
            fecha_contable,
            LEFT(fecha_trx, 8) AS fecha_trx, 
            documento, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx,
            GROUP_CONCAT(CONCAT(SUBSTR(fecha_trx,9,2), ':',
                                SUBSTR(fecha_trx,11,2), ':',
                                SUBSTR(fecha_trx,13,2), ' ($', CAST(valor AS STRING), ')', CAST(valor AS STRING)), ' | ') AS detalle_horas,
            SUM(valor) AS valor
            
    FROM {zn_r}.{comprobantes}
    WHERE ingestion_year = '{year}'
    AND ingestion_month = '{month}'
    AND ingestion_day = '{day}'
    GROUP BY origen,
            fecha_proceso,
            LEFT(fecha_trx, 8),
            documento,
            fecha_contable,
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
    tarjeta_transporte,
    codigo_trx,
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
    tipo_cuenta,
    tarjeta_transporte,
    codigo_trx
)

INSERT INTO {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month}) (
    SELECT
        A.origen,
        A.fecha_proceso,
        A.fecha_trx,
        A.fecha_contable,
        A.documento,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte,
        A.detalle_horas,
        A.codigo_trx,
        IFNULL(A.valor, 0) AS valor_uso,
        B.origen AS origen_depositos,
        B.fecha_proceso AS fecha_proceso_depositos,
        B.fecha_trx AS fecha_trx_depositos,
        B.documento AS documento_depositos,
        IFNULL(B.valor, 0) AS valor_depositos,
        B.detalle AS detalle_depositos,
        IFNULL(A.valor,0) - IFNULL(B.valor,0) AS valor_conciliado,
        CASE WHEN (IFNULL(A.valor,0) - IFNULL(B.valor,0)) = 0 THEN 'CONCILIADO'
             ELSE 'NO CONCILIADO'
        END AS estado_conciliacion,
        CASE WHEN ((A.origen = 'MATFFTRHUS' AND A.codigo_trx IN ('P15', 'B15')) OR (IFNULL(A.valor,0) - IFNULL(B.valor,0)) <> 0) THEN 'NO CONCILIADO'
        ELSE 'CONCILIADO'
        END AS saldo_cuenta,
        {day} AS ingestion_day
    FROM USOS_AGRUPADO AS A
    INNER JOIN DEPO_AGRUPADOS AS B
    ON A.documento = B.documento
    AND A.fecha_trx = B.fecha_trx
    AND A.nro_cuenta = B.nro_cuenta
    AND A.tipo_cuenta = B.tipo_cuenta
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_marcaciones;





