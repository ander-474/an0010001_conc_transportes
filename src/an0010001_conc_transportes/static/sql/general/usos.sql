INSERT OVERWRITE TABLE {zn_r}.{acroni}_pagos_cta_banco PARTITION(ingestion_year={year}, ingestion_month={month}) (

    SELECT
        'MATFFTRHUS' AS origen,
        trhusidt, 
        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        '{fecha_otras}' AS fecha_contable,
        CASE
            WHEN TREHUSIDC = 0 THEN NULL
            ELSE TREHUSIDC
        END AS documento,

        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx,
        TREHUSMT AS valor,
        'ABONO A EMPRESAS DE TRANSPORTES' AS descripcion,
        {day} AS ingestion_day

    FROM {zn_sp}.{usos}

    WHERE 
        TRHUSCBC IN ('M15','T15')
        AND TREHUFEP = {fecha_otras}
        AND year = {year} AND ingestion_month={month} AND ingestion_day={day} AND ingestion_year={year}

);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_pagos_cta_banco PARTITION(ingestion_year={year}, ingestion_month={month});