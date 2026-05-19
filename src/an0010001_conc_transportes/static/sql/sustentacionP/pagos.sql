
-- TODO: particiones
INSERT OVERWRITE TABLE {zn_r}.{acroni}_pagos PARTITION(ingestion_year, ingestion_month) (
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
    CAST(nro_rastreo AS STRING) AS nro_rastreo,
    estado_pago,
    origen,
    {year} AS ingestion_year, 
    {month} AS ingestion_month, 
    {day} AS ingestion_day
    FROM {zn_rf}.{pagos}
WHERE fecha_transmision = {fecha_ayer}
  AND nit_originador = '000000890903938'
  AND secuencia_lote in ('a0', 'A0')

);






/*
        FECHA_TRX	FEcha de la transmisión (FECTRANS en el YRHIS)	PAGOS	fecha_transmision
FECHA_ENVIO	Fecha envio ACH (origen tabla PACHI)	PAGOS	fecha_envio
NIT_BENEFICIARIO	Pondremos el nit del banco al que se dirige el pago ACH	PAGOS	nit_banco
NOMBRE_BANCO	El nombre del banco o la Entidad a la que se pago	PAGOS	nomb_beneficiario
NRO_CUENTA	número de cuenta original de la empresa a la que se hizo el pago ACH	PAGOS	nro_cta_beneficiario_original
SECUENC	secuencia lote	PAGOS	secuencia_lote
NITPAGA	nit originador	PAGOS	nit_originador
		PAGOS	
COD_RESP	Código de respuesta que va a tener el pago, para saber si fue exitoso, pendiente o rechazado	PAGOS	cod_respuesta
VALOR	Valor del pago que se hizo a la entidad ACH	PAGOS	valor_trx
NATURALEZA	Se coloca la descripción del código de respuesta	PAGOS	descripcion_respuesta
NRO_RASTREO	Número de rastreo	PAGOS	nro_rastreo
ESTADO_PAGO	Estado del pago	PAGOS	estado_pago
ORIGEN		PAGOS	Se debe colocar 'PAGOS'




nit originador	Se filtra por el nit originador bnacolombia	PAGOS	nit_originador	nit_originador = '000000890903938'	
Filtro de cuencia de lote	Se filtra por la secuencia del lote que es a0	PAGOS	secuencia_lote	secuencia_lote in ('a0', 'A0')	Si un pago queda pendiente o rechazado, se debe contar con eso porque genera una contabilidad, y generar una alerta
Fecha	Se filtra por la fecha 	PAGOS	fecha_transmision	Si venimos de días no hábiles se acumula desde el ultimo día habíl a hoy. Si no solo se consulta el día de ayer 	
*/