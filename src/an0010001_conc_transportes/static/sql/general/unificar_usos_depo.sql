DROP TABLE IF EXISTS {zn_p}.{acroni}_usos_depo;

CREATE TABLE IF NOT EXISTS {zn_p}.{acroni}_usos_depo (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    documento STRING,
    nombre STRING, 
    nro_cuenta STRING,
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    tarjeta_banco STRING,
    codigo_trx STRING,
    valor DOUBLE,
    descripcion STRING
)
;

INSERT INTO {zn_p}.{acroni}_usos_depo
    SELECT  origen, 
            fecha_proceso, 
            fecha_trx,
            documento, 
            nombre, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            tarjeta_banco,
            codigo_trx,
            valor,
            descripcion
    FROM {zn_r}.{comprobantes}
    WHERE ingestion_year='{year}'
    AND ingestion_month='{month}'
    AND ingestion_day = '{day}'
;

INSERT INTO {zn_p}.{acroni}_usos_depo
    SELECT
        origen,
        fecha_proceso,
        fecha_trx,
        documento,
        '' as nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        tarjeta_banco,
        codigo_trx,
        valor,
        descripcion
    FROM {zn_r}.{acroni}_depositos
    WHERE ingestion_year={year}
    AND ingestion_month={month}
    AND ingestion_day={day}
;

COMPUTE STATS {zn_p}.{acroni}_usos_depo;