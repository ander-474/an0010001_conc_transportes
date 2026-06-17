


INSERT INTO {zn_r}.{acroni}_hist_rechazos PARTITION(ingestion_year={year}, ingestion_month={month})(
SELECT 
    'RECHAZOS' AS ORIGEN,
    MTRFECULT AS FECHA_PROCESO,
    MTRFECINI AS FECHA_TRX,
    MTRNRODIA AS DIAS,
    MTRNROINT AS INTENTOS,
    MTRMSGERR AS MSG_ERROR,
    MTRNRODOC AS DOCUMENTO,
    MTRNOMBRE AS NOMBRE,
    MTRNROCTA AS NRO_CUENTA,
    MTRTIPCTA AS TIPO_CUENTA,
    MTRTRJBAN AS TARJETA_BANCO,
    MTRTRJTRA AS TARJETA_TRANS,
    MTRCODEMP AS CODIGO_TRX,
    MTRVLRCBR AS VALOR,
    MTRESTADO AS ESTADO,
    CASE WHEN MTRESTADO = 'V' THEN 'VENCIDO'
         WHEN MTRESTADO = 'P' THEN 'PENDIENTE'
         ELSE 'PENDIENTE POR COBRAR' END AS DESCRIPCION_ESTADO,

    CASE WHEN MTRFECINI < {fecha_fuera_temporalidad} THEN 'fuera de temporalidad'
    END AS OBSERVACION,
    {day} AS ingestion_day
FROM {zn_sp}.{hre}
WHERE year = {year} AND month={month} AND ingestion_day={day} AND
MTRFECINI >= {fecha_consulta} AND MTRFECINI <= {fecha_revisar}
);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_hist_rechazos PARTITION(ingestion_year={year}, ingestion_month={month});