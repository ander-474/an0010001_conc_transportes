DROP TABLE IF EXISTS {zn_p}.{acroni}_usos_agrupados;

CREATE TABLE IF NOT EXISTS {zn_p}.{acroni}_usos_agrupados (
    origen STRING,
    fecha_proceso STRING,
    fecha_proceso_busqueda STRING,
    documento STRING,
    nro_cuenta STRING, 
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    codigo_trx STRING,
    fecha_trx STRING,
    detalle_horas STRING,
    valor DECIMAL(38,2)
) PARTITIONED BY (
    ingestion_year INT,
    ingestion_month INT,
    ingestion_day INT
);

INSERT OVERWRITE TABLE {zn_p}.{acroni}_usos_agrupados
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
)
SELECT
    origen,
    fecha_proceso,

    CASE
        WHEN codigo_trx = 'B15'
        THEN CAST(
            FROM_TIMESTAMP(
                DAYS_SUB(
                    TO_TIMESTAMP(fecha_proceso,'yyyyMMdd'),
                    1
                ),
                'yyyyMMdd'
            ) AS STRING
        )
        ELSE fecha_proceso
    END AS fecha_proceso_busqueda,

    MAX(IFNULL(documento,'0')) AS documento,

    nro_cuenta,
    tipo_cuenta,
    GROUP_CONCAT(
        tarjeta_transporte, ' | '
    ) AS tarjeta_transporte,
    codigo_trx,

    LEFT(MAX(fecha_trx),8) AS fecha_trx,

    GROUP_CONCAT(
        CONCAT(
            LEFT(fecha_trx,8),
            ' ',
            SUBSTR(fecha_trx,9,2),
            ':',
            SUBSTR(fecha_trx,11,2),
            ':',
            SUBSTR(fecha_trx,13,2),
            ' ($',
            CAST(valor AS STRING),
            ')'
        ),
        ' | '
    ) AS detalle_horas,

    SUM(CAST(valor AS DECIMAL(38,2))) AS valor

FROM {zn_r}.{comprobantes}
WHERE ingestion_year='{year}'
  AND ingestion_month='{month}'
  AND ingestion_day='{day}'
GROUP BY
    origen,
    fecha_proceso,
    nro_cuenta,
    tipo_cuenta,
    codigo_trx;
COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_usos_agrupados
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
);


----------------------------------------------------
DROP TABLE IF EXISTS {zn_p}.{acroni}_depo_agrupados;

CREATE TABLE IF NOT EXISTS {zn_p}.{acroni}_depo_agrupados (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    documento STRING,
    nro_cuenta STRING,
    tipo_cuenta STRING,
    valor DECIMAL(38,2),
    detalle STRING
)
PARTITIONED BY (
    ingestion_year INT,
    ingestion_month INT,
    ingestion_day INT
)
STORED AS PARQUET;


INSERT OVERWRITE TABLE {zn_p}.{acroni}_depo_agrupados
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
)
SELECT
    origen,
    fecha_proceso,
    fecha_trx,
    documento,
    nro_cuenta,
    tipo_cuenta,

    SUM(CAST(valor AS DECIMAL(38,2))) AS valor,

    GROUP_CONCAT(
        CONCAT(
            origen,
            CAST(codigo_trx AS STRING),
            ':',
            CAST(valor AS STRING)
        ),
        ' | '
    ) AS detalle

FROM {zn_r}.{acroni}_depositos
WHERE ingestion_year={year}
  AND ingestion_month={month}
  AND ingestion_day={day}
GROUP BY
    origen,
    fecha_proceso,
    fecha_trx,
    documento,
    nro_cuenta,
    tipo_cuenta;
COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_depo_agrupados
PARTITION(
    ingestion_year={year},
    ingestion_month={month},
    ingestion_day={day}
);