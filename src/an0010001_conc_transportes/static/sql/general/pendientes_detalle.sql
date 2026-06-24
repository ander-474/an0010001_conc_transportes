



WITH PENDIENTES AS (
    SELECT
        C.fecha_proceso,
        C.fecha_trx,
        C.fecha_contable,
        C.documento,
        C.nombre,
        C.nro_cuenta,
        C.tipo_cuenta,
        C.tarjeta_transporte,
        C.codigo_trx,
        C.Valor,
        M.valor_depositos,
        SUM(C.valor) OVER 
                    (
                        PARTITION BY 
                        C.documento, C.nro_cuenta, C.tipo_cuenta, 
                        C.tarjeta_transporte, C.codigo_trx, C.fecha_proceso ORDER BY C.fecha_proceso
                    ) AS acumulado_uso
    FROM {zn_r}.{comprobantes} C
    RIGHT JOIN {zn_r}.{acroni}_marcaciones M ON C.documento = M.documento 
                                            AND C.nro_cuenta = M.nro_cuenta 
                                            AND C.tipo_cuenta = M.tipo_cuenta 
                                            AND C.tarjeta_transporte = M.tarjeta_transporte 
                                            AND C.codigo_trx = M.codigo_trx
                                            AND M.estado_conciliacion = 'NO CONCILIADO'
                                            AND M.ingestion_year = {year}
                                            AND M.ingestion_month = {month}
                                            AND M.ingestion_day = {day}
    WHERE C.ingestion_year = '{year}'
    AND C.ingestion_month = '{month}'
    AND C.ingestion_day = '{day}'
)


INSERT INTO {zn_r}.{acroni}_pendientes_detalle PARTITION(ingestion_year={year}, ingestion_month={month}) (
    SELECT
        fecha_proceso,
        fecha_trx,
        fecha_contable,
        documento,
        nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        codigo_trx,
        Valor,
        GREATEST(0,
                 LEAST(valor, valor_depositos - (acumulado_uso - valor))) AS valor_saldado,

        valor - GREATEST(0,
                 LEAST(valor, valor_depositos - (acumulado_uso - valor))) AS valor_pendiente,
        --valor_depositos,
        --acumulado_uso,
        {day} AS ingestion_day
    FROM PENDIENTES
);
COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_pendientes_detalle PARTITION(ingestion_year={year}, ingestion_month={month});