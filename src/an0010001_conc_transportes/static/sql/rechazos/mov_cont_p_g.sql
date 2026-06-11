SELECT 
    GNDTEN,
    gndttr,
    gnnoba,
    gntram,
    gndesc,
    gntrcd
    FROM {zn_saf}.{gldytd}
    AND gntram != 0
    AND gndesc LIKE '%CRÉDITO CXC MEDIOS DE TRANSPOR%'
    AND gndttr >= {fecha_revisar}
    AND year = {year} --particiones
    AND month ={month};