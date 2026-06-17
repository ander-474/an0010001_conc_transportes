


WITH RECHAZOS_HOY AS (

    SELECT
        origen,
        fecha_proceso,
        fecha_trx,
        dias,
        intentos,
        msg_error,
        documento,
        nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_banco,
        tarjeta_trans,
        codigo_trx,
        valor,
        estado,
        descripcion_estado,
        observacion,
        ingestion_day,
        ingestion_year,
        ingestion_month
    FROM proceso.conc_transporte_temp_hist_rechazos
    WHERE ingestion_year = YEAR(CURRENT_DATE())
      AND ingestion_month = MONTH(CURRENT_DATE())
      AND ingestion_day = DAY(CURRENT_DATE())
      AND estado = 'P'
      AND UPPER(TRIM(observacion)) = 'FUERA DE TEMPORALIDAD'

),

RECHAZOS_AYER AS (

    SELECT
        origen,
        fecha_proceso,
        fecha_trx,
        dias,
        intentos,
        msg_error,
        documento,
        nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_banco,
        tarjeta_trans,
        codigo_trx,
        valor,
        estado,
        descripcion_estado,
        observacion,
        ingestion_day,
        ingestion_year,
        ingestion_month
    FROM proceso.conc_transporte_temp_hist_rechazos
    WHERE ingestion_year = YEAR(DATE_SUB(CURRENT_DATE(),1))
      AND ingestion_month = MONTH(DATE_SUB(CURRENT_DATE(),1))
      AND ingestion_day = DAY(DATE_SUB(CURRENT_DATE(),1))
      AND estado = 'A'

),

CAMBIOS_ESTADO AS (

    SELECT
        h.origen,
        h.fecha_proceso,
        h.fecha_trx,
        h.dias,
        h.intentos,
        h.msg_error,
        h.documento,
        h.nombre,
        h.nro_cuenta,
        h.tipo_cuenta,
        h.tarjeta_banco,
        h.tarjeta_trans,
        h.codigo_trx,
        h.valor,
        a.estado AS estado_anterior,
        h.estado AS estado_actual,
        h.descripcion_estado,
        h.observacion,
        h.ingestion_day,
        h.ingestion_year,
        h.ingestion_month
    FROM RECHAZOS_HOY h
    INNER JOIN RECHAZOS_AYER a
        ON h.documento      = a.documento
       AND h.nro_cuenta     = a.nro_cuenta
       AND h.codigo_trx     = a.codigo_trx
       AND h.valor          = a.valor
       AND h.fecha_trx      = a.fecha_trx
       AND h.tarjeta_trans  = a.tarjeta_trans
)

INSERT INTO {zn_r}.{acroni}_recuperaciones PARTITION(ingestion_year={year}, ingestion_month={month})(
    SELECT 
    origen,
    fecha_proceso,
    fecha_trx,
    dias,
    intentos,
    msg_error,
    documento,
    nombre,
    nro_cuenta,
    tipo_cuenta,
    tarjeta_banco,
    tarjeta_trans,
    codigo_trx,
    valor,
    estado_anterior,
    estado_actual,
    descripcion_estado,
    observacion,
    ingestion_day,
    ingestion_year,
    ingestion_month
FROM CAMBIOS_ESTADO;
);
COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_recuperaciones PARTITION(ingestion_year={year}, ingestion_month={month})