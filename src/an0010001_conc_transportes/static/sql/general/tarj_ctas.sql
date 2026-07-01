DROP TABLE IF EXISTS {zn_p}.tmp_tarj_ctas;

CREATE TABLE {zn_p}.tmp_tarj_ctas STORED AS PARQUET AS
with tarj as (
    SELECT tjestado, 
    tjesttardb, 
    tjnrobco, 
    tjnrotrj,
    case 
        when tjnrobco = {banco_MasterDebit} then concat('530691',lpad(cast(tjnrotrj as string),10,'0'))
        when tjnrobco = {banco_Maestro} then concat('601660',lpad(cast(tjnrotrj as string),10,'0'))
    end tarjeta, 
    tjnrodoc, 
    tjclsdoc
FROM {zn_sc}.{tarj}
where year = {year}
    AND month = {month}
    AND day = {day}
    and tjnrobco in (
        {banco_MasterDebit},
        {banco_Maestro}
    )
),
ctas as (
    SELECT caestado, 
    canrobco, 
    canrotrj, 
    canroclv, 
    case 
        when caclscta = 1 then 'D'
        when caclscta = 7 then 'S'
    end as tipo_cuenta,
    canroofc, 
    canrocta,
    cast(concat(lpad(cast(canroofc as string),3,'0'), lpad(cast(canrocta as string),8,'0')) as DECIMAL(11,0)) as cuenta
FROM {zn_sc}.{ctas}
where year = {year}
    and month = {month}
    and day = {day}
    and canrobco in (
        {banco_MasterDebit},
        {banco_Maestro}
    )
    and caestado = 'A'
    and caclscta in (1,7)
),
tmp as (
select tjestado, 
    tjesttardb, 
    tjnrobco, 
    tarjeta,
    tjnrodoc, 
    tjclsdoc,
    caestado, 
    cuenta,
    tipo_cuenta,
    canroclv
from tarj
inner join ctas
on tjnrotrj = canrotrj
and tjnrobco = canrobco
),
tmp2 as (
select tjestado, 
    tjesttardb, 
    tjnrobco, 
    tarjeta,
    tjnrodoc, 
    tjclsdoc,
    caestado, 
    cuenta,
    tipo_cuenta,
    canroclv,
    row_number() over (partition by tarjeta order by canroclv desc) as rn
from tmp
)
select tjestado, 
    tjesttardb, 
    tjnrobco, 
    tarjeta,
    tjnrodoc, 
    tjclsdoc,
    caestado, 
    cuenta,
    tipo_cuenta,
    canroclv
    from tmp2
    where rn = 1
;


COMPUTE STATS {zn_p}.tmp_tarj_ctas;