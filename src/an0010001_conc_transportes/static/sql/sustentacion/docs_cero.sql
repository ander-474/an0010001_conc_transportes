INSERT OVERWRITE 
TABLE {zn_p}.conc_transporte_usos_{fecha_num}

    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        C.TJNRODOC AS documento,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion,
        RIGHT(B.TRMORTB, 10) AS tarjeta_banco,
        {year} AS ingestion_year,
        {month} AS ingestion_month,
        {day} AS ingestion_day
    FROM {zn_p}.conc_transporte_usos_{fecha_num} AS A
    LEFT JOIN {zn_sp}.{mor} AS B ON LPAD(A.tarjeta_transporte, 12, '0') = B.TRMORTT
    LEFT JOIN {zn_sc}.{tarj} AS C ON RIGHT(B.TRMORTB, 10) = C.TJNROTRJ
    WHERE (A.documento = 0 OR A.documento IS NULL)
          AND (A.codigo_trx = 'P15' OR A.codigo_trx = 'B15' OR A.codigo_trx = 'T15');



INSERT OVERWRITE 
TABLE {zn_p}.conc_transporte_usos_{fecha_num}

    SELECT 
        A.origen, 
        A.fecha_proceso, 
        A.fecha_trx, 
        A.fecha_contable,
        C.TJNRODOC AS documento,
        A.tarjeta_transporte, 
        A.codigo_trx, 
        A.valor, 
        A.descripcion,
        RIGHT(B.TRMORTB, 10) AS tarjeta_banco,
        {year} AS ingestion_year,
        {month} AS ingestion_month,
        {day} AS ingestion_day
    FROM {zn_p}.conc_transporte_usos_{fecha_num} AS A
    LEFT JOIN {zn_sp}.{mor} AS B ON LPAD(A.tarjeta_transporte, 8, '0') = B.TRMORTT
    LEFT JOIN {zn_sc}.{tarj} AS C ON RIGHT(B.TRMORTB, 10) = C.TJNROTRJ
    WHERE (A.documento = 0 OR A.documento IS NULL)
          AND (A.codigo_trx = 'M15'); -- TODO: Revisar T15

s