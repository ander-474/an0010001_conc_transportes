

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
FROM {zn_r}.{acroni}_recuperaciones;
Where ingestion_year = {year} and
ingestion_month = {month} and
ingestion_day = {day}