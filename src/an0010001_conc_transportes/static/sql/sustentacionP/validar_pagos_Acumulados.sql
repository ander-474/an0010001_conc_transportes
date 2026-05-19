SELECT 
    GNDTEN,
    gndttr,
    gnnoba,
    gntram,
    gndesc
    FROM {zn_saf}.{gldytd}
    WHERE SUBSTR(gnnoba,1, 4) = 'PETM'
    AND gntram <> '0'
    AND gndesc LIKE '%PAGO A EMPRESAS DE TRANSPORTES%'
    AND gndttr = '{fecha_revisar}'
    AND year = {year} AND month = {month};