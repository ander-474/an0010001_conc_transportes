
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
WHERE fecha_transmision >= {fecha_revisar} AND fecha_transmision < {fecha_num}
  AND nit_originador = '000000890903938'
  AND secuencia_lote in ('a0', 'A0')
  AND year = {year} AND month = {month});

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_pagos PARTITION(ingestion_year = {year}, ingestion_month = {month}, ingestion_day = {day});




--EJEMPLO para el 27 de mayo 2026, entonces el rango a consultar el HRE seria
-- desde el 3 de marzo 2026 hasta el 26 mayo 2026, y todo lo menor al 3 de abril de 2026 se marca como fuera de temporalidad
--