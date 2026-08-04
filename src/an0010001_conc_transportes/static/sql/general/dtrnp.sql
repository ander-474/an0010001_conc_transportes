

WITH llavero_priorizado AS (

    SELECT
        B.num_prod,
        C.llave_mdm,
        C.llave_fuente,
        C.desc_tipo_documento,
        ROW_NUMBER() OVER (
            PARTITION BY B.num_prod
            ORDER BY CASE
                WHEN UPPER(TRIM(C.desc_tipo_documento)) <> 'NIT' THEN 1
                ELSE 2
            END
        ) AS rn

    FROM {zn_rf}.{relacion_c_p} B

    INNER JOIN {zn_rf}.{llavero} C
        ON B.llave_sistema = CAST(C.llave_fuente AS BIGINT)
       AND C.year = {year_mdm}
       AND C.month = {month_mdm}
       AND C.day = {day_mdm}

    WHERE B.year = {year_mdm}
      AND B.month = {month_mdm}
      AND B.day = {day_mdm}
      AND TRIM(B.desc_cod_prod) IN (
          'CUENTA DE AHORROS',
          'CUENTA CORRIENTE'
      )
      AND TRIM(B.desc_tipo_relacion) = 'TITULAR'

)

INSERT OVERWRITE TABLE {zn_r}.{acroni}_depositos PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (
SELECT DISTINCT 'dtrnp' AS origen,
        CAST(A.DTPSDT AS STRING) AS fecha_proceso, 
        CAST(A.DTDATE AS STRING) AS fecha_trx,
        'N/A' AS fecha_contable,
        D.numero_id AS documento,
        D.nombre_o_razon_social AS nombre,
        CAST(A.dtacct AS STRING) AS nro_cuenta,
        A.dttapc AS tipo_cuenta,
        'N/A' AS tarjeta_transporte,
        LEFT(dtdes2,16) AS tarjeta_banco,
        CAST(A.dttxcd AS STRING) AS codigo_trx,
        CASE WHEN A.dttxcd = 6071 THEN "CR"
             WHEN A.dttxcd = 5784 THEN "CR"
             WHEN A.dttxcd = 6075 THEN "CR"
             --WHEN A.dttxcd = 6072 THEN "DB"
             --WHEN A.dttxcd = 5785 THEN "DB"
        END AS naturaleza,
        CAST(A.dtpodn AS STRING) AS nro_rastreo,
        A.dtamt * -1 AS valor,
        CASE WHEN A.dttxcd = 6071 THEN "DÉBITO X UTILIZ TARJERA EN MED" 
             WHEN A.dttxcd = 5784 THEN "REV ABONO EMPRESA DE TRANSPORT"
             WHEN A.dttxcd = 6075 THEN "CXC NO MONETARIA DEBITO UTILIZ"
             --WHEN A.dttxcd = 6072 THEN "REV COBRO VIAJE TRANSPORTE MASIVO" 
             --WHEN A.dttxcd = 5785 THEN "REV COBRO VIAJE DE TRANSPORTES"
        END AS descripcion,
        'N/A' AS serie_tarjeta
        FROM {zn_sp}.{dtrnp} AS A
        
        LEFT JOIN llavero_priorizado C
               ON A.dtacct = C.num_prod
               AND C.rn = 1

          LEFT JOIN {zn_rf}.{datos_generales} D
               ON C.llave_mdm = D.llave_mdm
               AND D.year = {year_mdm}
               AND D.month = {month_mdm}
               AND D.day = {day_mdm}


               
        WHERE A.dttxcd IN (6071, 5784, 6075 ) -- 6072 5785
        AND A.year = {year} AND A.month= {month} AND A.day={day}
        AND A.DTPSDT = {fecha_ayer}
        AND A.dtamt <> 0

);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_depositos PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day});

