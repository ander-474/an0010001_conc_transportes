


SELECT 
    GNDTEN,
    gndttr,
    gnnoba,
    gntram,
    gndesc,
    gntrcd
    FROM {zn_saf}.{gldytd}
    WHERE LEFT(gnnoba, 4) = 'TC0H'
    AND gntram != 0
    AND gndesc LIKE '%PAGOS POR UTILIZACIONES TRANSP%'
    AND gndttr = {fecha_revisar}
    AND gntrcd = 2
    AND year = {year} --particiones
    AND month {mes_anterior_actual} --particiones;