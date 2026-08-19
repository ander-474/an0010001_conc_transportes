

INSERT OVERWRITE TABLE {zn_r}.{acroni}_pagos PARTITION(ingestion_year = {year}, ingestion_month = {month}, ingestion_day = {day}) (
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
    estado_pago
    FROM {zn_rf}.{pagos}
WHERE fecha_transmision = {fecha_ayer}
  AND nit_originador = '000000890903938'
  AND UPPER(TRIM(nomb_beneficiario)) IN ('BANCO DE BOGOTA', 'BANCO DE BOGOTÁ', 'BANCO CAJA SOCIAL BCSC')
  AND TRIM(nit_banco) IN ('860002964', '860007335', '830055897')
  AND secuencia_lote in ('a0', 'A0')
  AND year = {year} AND month = {month}
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_pagos PARTITION(ingestion_year = {year}, ingestion_month = {month}, ingestion_day = {day});