INSERT OVERWRITE TABLE {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (
    SELECT  origen, 
            fecha_proceso, 
            fecha_trx,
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
            documento,
            case
                when documento RLIKE '^(500|600|300)' THEN SUBSTR(documento, 4)
                else documento
            end as documento_sin_prefijo, 
            nombre, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            tarjeta_banco,
            codigo_trx,
            valor,
            descripcion
    FROM {zn_r}.{comprobantes}
    WHERE ingestion_year={year}
    AND ingestion_month={month}
    AND ingestion_day = {day}
);

INSERT INTO {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year={year}, ingestion_month={month}, ingestion_day={day})(
    SELECT
        origen,
        fecha_proceso,
        fecha_trx,
        fecha_proceso as fecha_proceso_busqueda,
        documento,
        case
            when documento RLIKE '^(500|600|300)' THEN SUBSTR(documento, 4)
            else documento
        end as documento_sin_prefijo, 
        nombre,
        nro_cuenta,
        tipo_cuenta,
        tarjeta_transporte,
        tarjeta_banco,
        codigo_trx,
        (valor * (-1)) AS valor,
        descripcion
    FROM {zn_r}.{acroni}_depositos
    WHERE ingestion_year={year}
    AND ingestion_month={month}
    AND ingestion_day={day}
);

COMPUTE INCREMENTAL STATS {zn_p}.{acroni}_usos_depo PARTITION (ingestion_year={year}, ingestion_month={month}, ingestion_day={day});