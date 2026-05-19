
INSERT INTO {zn_r}.{acroni}_pagos PARTITION(ingestion_year = {year}, ingestion_month = {month})
SELECT
    CAST(fecha_transmision AS STRING) AS fecha_transmision,
    CAST(fecha_envio AS STRING) AS fecha_envio,
    nit_banco,
    nomb_beneficiario,
    nro_cta_beneficiario_original,
    secuencia_lote,
    nit_originador,
    cod_respuesta,
    valor_trx,
    descripcion_respuesta,
    cast(nro_rastreo as string) as nro_rastreo,
    estado_pago,
    origen,
    {day} AS ingestion_day
    FROM {zn_rf}.{pagos}
WHERE fecha_transmision >= {fecha_revisar} AND fecha_transmision < {fecha_num}
  AND nit_originador = '000000890903938'
  AND secuencia_lote in ('a0', 'A0')
  AND year = {year} AND month = {month};

COMPUTE STATS {zn_r}.{acroni}_pagos;
