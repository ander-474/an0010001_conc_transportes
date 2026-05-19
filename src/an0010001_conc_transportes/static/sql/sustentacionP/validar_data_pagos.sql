SELECT
    fecha_transmision,
    fecha_envio,
    nit_banco,
    nomb_beneficiario,
    nro_cta_beneficiario_original,
    secuencia_lote,
    nit_originador,
    cod_respuesta,
    valor_trx,
    descripcion_respuesta,
    nro_rastreo,
    estado_pago,
    origen,
    ingestion_year, 
    ingestion_month, 
    ingestion_day
    FROM {zn_rf}.{acroni}_pagos
    WHERE ingestion_year = {year}
    AND ingestion_month = {month}
    AND ingestion_day = {day}