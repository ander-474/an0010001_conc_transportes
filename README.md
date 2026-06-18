# Orq 2 an0010001 conc transportes

---

## Introducción

---

## Arquitectura del Proceso

El proyecto está diseñado bajo una arquitectura modular orientada a objetos, apoyándose fuertemente en el framework corporativo (`orquestador2`, `vspc_config_utils`, `master_validation`). Funciona como un pipeline ETL (Extract, Transform, Load) programado y automatizado.

### Flujo Principal (`ejecucion.py`)

Punto de entrada de la aplicación.

1. Carga la configuración desde `static/config.json`.
2. Configura los logs corporativos y valida parámetros del CLI.
3. Instancia los **Steps** del orquestador (`SustentacionP` y `Comprobante`).
4. Valida umbrales de calidad de la fuente con `Master_val`.
5. Ejecuta secuencialmente los Steps si los umbrales lo permiten.
6. Realiza un respaldo de logs en HDFS/S3 y notifica resúmenes globales por correo electrónico.

### Clases Core (Steps)

#### `Conciliador` (Hereda de `Step` de orquestador2)

Clase padre que agrupa la lógica en común para las fases del pipeline.

- `cargar_configuracion()`: Mapea nombres de bases de datos/tablas dinámicamente según el ambiente (Enmascarado vs Producción).
- `extract_comun_usos()`: Ejecuta las consultas base de lectura compartidas entre las demás etapas.
- `extract_info_usos()`: Trae datos pre-transformados al runtime de Pandas para chequeos.
- `validar_calidad_usos()`: Revisa huérfanos e inconsistencias usando scripts SQL de calidad.

#### `Comprobante` (Hereda de `Conciliador`)

Su responsabilidad es auditar que la cuenta contable cuadre. En caso de atrasos en contabilidad, acumula la base.

- `control_comprobante_acumulado()`: Consulta `GLDYTD` retrocediendo días si es necesario, hasta encontrar un comprobante con saldo diferente de 0.
- `consultar_comprobantes_pasados()`: Extrae de la base histórica si el comprobante no estuvo al día para acumularlo.
- `extract_info_depositos()`: Lanza la extracción y cruce contra las fuentes financieras `DTRNP` y `DRECO`.

#### `SustentacionP` (Hereda de `Conciliador`)

Audita que los pagos ACH cruzados con la base de origen de transportes sean consistentes.

- `extract_info_gldytd()` / `extract_info_pagos()`: Extrae la metadata del comprobante contable y las transmisiones ACH.
- `validar_pagos()`: Analiza el `estado_pago`. Si detecta fallas (`not in ('E', 'P')`), notifica a los responsables enviando un correo HTML tabular con `EnviarReporte`.
- `validar_pagos_acumulados()` / `__traer_datos_acumulados()`: Si detecta que hay pagos anteriores rechazados o devueltos, los re-acumula y vuelve a inyectar al pipeline.

### Utilidades (`utilidades.py`)

- **`Scheduler`**: Con base en `holidays_co`, detecta dinámicamente si es día hábil, festivo o fin de semana, para proveer fechas transaccionales exactas.
- **`EnviarReporte`**: Carga una plantilla visual HTML via `Jinja2` para enviar alertas enriquecidas sobre pagos caídos en formato de tabla.
- **`Debug`**: Herramienta de trazabilidad que fuerza la exportación de DataFrames intermedios a Excel (`.xlsx`) durante pruebas locales.

---

## Esquema de Datos

El pipeline consume desde zonas seguras (`proceso_enmascarado` / Producción) y genera salidas analíticas particionadas.

### Tablas de Entrada (Fuentes de Verdad)

| Tabla Física                     | Tipo          | Descripción                                                                        |
| --------------------------------- | ------------- | ----------------------------------------------------------------------------------- |
| `MAT_MATLIBRAMD_MATFFTRHUS`     | Transaccional | Log crudo transaccional de usos (viajes) de clientes                                |
| `BVD_VISIONR_DTRNP` / `DRECO` | Transaccional | Depósitos financieros detectados (Créditos/Débitos)                              |
| `CCSAP_VISIONR_GLDYTD`          | Financiero    | Cuentas contables para validación de saldo del día (`gntram`)                   |
| `fcr_pab_transacciones_pagos`   | Transaccional | Trazabilidad ACH originada por el banco hacia empresas                              |
| `MAT_*` / `CAB_*`             | Maestras      | Homologaciones `MAE`, `MOR`, `TARJ` para cruzar y corregir documentos en cero |
| `fcr_mdm_*`                     | Maestras      | Llaveros y datos generales de clientes (Nombres, ID de la MDM)                      |

### Tablas Intermedias (Procesamiento Temporal)

| Tabla Física                            | Descripción                                                                                           |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `conc_transporte_temp_pagos_cta_banco` | Homologación temporal de la base de usos (filtra M15/T15 y aplica lógica de calendarios/documentos). |

### Tablas de Salida (Resultados Finales)

Las tablas resultantes (usualmente bajo `{acroni}_*`) estarán particionadas por `ingestion_year` e `ingestion_month`.

| Tabla Física                                         | Componente             | Descripción                                                                                                                                                                       |
| ----------------------------------------------------- | ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **`conc_transporte_temp_depositos`**          | `Comprobante`        | Base de Depósitos unificada (`DTRNP` + `DRECO`) cruzada contra cuentas activas.                                                                                               |
| **`conc_transporte_temp_pagos`**              | `SustentacionP`      | Base depurada de pagos ACH (incluye extracción y re-intentos de rechazados anteriores).                                                                                           |
| **`conc_transporte_temp_usos_sustentacionP`** | `SustentacionP`      | Universo final de viajes que aplicaron efectivamente para liquidación y pago, subsanando identificaciones ausentes.                                                               |
| **`comprobantes_conc_transporte`**            | `Comprobante`        | Histórico permanente que guarda saldos de cuadre. Se usa como backup si un día "no está al día".                                                                               |
| **`conc_transporte_temp_marcaciones`**        | *(SQL / Marcación)* | Resultado del Join Total. Determina definitivamente si el viaje fue**CONCILIADO** (existe el uso y su depósito contable espejo) o **NO CONCILIADO** marcando alertas. |

### DDL: Creación de Tablas de Salida

Para que el pipeline pueda escribir los resultados usando `INSERT OVERWRITE` o `INSERT INTO` sin arrojar errores de que la tabla no existe en la primera ejecución de un ambiente nuevo, es necesario ejecutarlas primero.

<details>
<summary><b>Haz clic para ver/copiar los scripts DDL de creación de tablas</b></summary>

```sql

-- 1. Tabla Temporal de Usos
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_pagos_cta_banco (
    origen STRING,
    fecha_proceso DECIMAL(8,0),
    fecha_trx STRING,
    fecha_contable STRING,
    documento DECIMAL(16,0),
    tarjeta_transporte STRING,
    codigo_trx STRING,
    valor DECIMAL(7,0),
    descripcion STRING,
    ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
--COMPUTE STATS proceso.conc_transporte_temp_pagos_cta_banco

-- 2. Tabla Consolidada de Depósitos
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_depositos (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    fecha_contable STRING,
    documento STRING,
    nombre STRING,
    nro_cuenta STRING,
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    codigo_trx STRING,
    naturaleza STRING,
    nro_rastreo STRING,
    valor DECIMAL(15,2),
    descripcion STRING,
    serie_tarjeta STRING,
    ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
--COMPUTE STATS proceso.conc_transporte_temp_depositos;

-- 3. Tabla de Pagos Procesados
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_pagos (
    fecha_transmision BIGINT,
    fecha_envio BIGINT,
    nit_banco STRING,
    nomb_beneficiario STRING,
    nro_cta_beneficiario_original STRING,
    secuencia_lote STRING,
    nit_originador STRING,
    cod_respuesta STRING,
    valor_trx DECIMAL(18,2),
    descripcion_respuesta STRING,
    nro_rastreo BIGINT,
    estado_pago STRING,
    ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
--COMPUTE STATS proceso.conc_transporte_temp_pagos;

-- 4. Tabla Usos Sustentación
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_usos_sustentacionP (
    origen STRING, 
    fecha_proceso STRING, 
    fecha_trx STRING, 
    fecha_contable STRING, 
    documento STRING, 
    nombre STRING, 
    nro_cuenta STRING, 
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    codigo_trx STRING,
    valor DOUBLE,
    descripcion STRING,
    ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
--COMPUTE STATS proceso.conc_transporte_temp_usos_sustentacionP;

-- 5. Tabla de Marcación / Conciliación
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_marcaciones (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    documento STRING,
    nro_cuenta STRING,
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    detalle_horas STRING,
    codigo_trx STRING,
    valor DOUBLE,
    origen_depositos STRING,
    nro_cuenta_depo,
    tipo_cuenta_depo,
    fecha_proceso_depositos STRING,
    documento_depositos STRING,
    valor_depositos DECIMAL(15,2),
    detalle_depositos STRING,
    fecha_trx_depo STRING,
    valor_conciliado DOUBLE,
    estado_conciliacion STRING,
    saldo_cuenta STRING,
    tipo_match STRING,
    ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
--COMPUTE STATS proceso.conc_transporte_temp_marcaciones;

-- 6. TABLA DONDE SE ALMACENAN LOS COMBROBANTES QUE ARROJA LA CONCILIACIÓN
CREATE TABLE IF NOT EXISTS proceso.comprobantes_conc_transporte (
    origen STRING,
    fecha_proceso STRING,
    fecha_trx STRING,
    fecha_contable STRING,
    documento STRING,
    nombre STRING,
    nro_cuenta STRING,
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    codigo_trx STRING,
    valor DOUBLE,
    descripcion STRING
)
PARTITIONED BY (
    ingestion_year STRING,
    ingestion_month STRING,
    ingestion_day STRING
)
STORED AS PARQUET;
--COMPUTE STATS proceso.comprobantes_conc_transporte;


-- para guardar la contabilidad:
CREATE TABLE IF NOT EXISTS proceso.conc_transporte_temp_contabilidad (
    fecha_efectiva DECIMAL(8,0) COMMENT 'Fecha efectiva de la transacción (gndten)',
    fecha_contable DECIMAL(8,0) COMMENT 'Fecha contable del registro (gndttr)',
    nro_cuenta DECIMAL(12,0) COMMENT 'Número de la cuenta SAP (gnnoac)',
    record STRING COMMENT 'Campo de registro/referencia (gnnoba)',
    valor DOUBLE COMMENT 'Valor acumulado de la transacción (gntram)',
    descripcion STRING COMMENT 'Descripción del movimiento SAP (gndesc)',
    naturaleza STRING COMMENT 'Naturaleza del movimiento / código de registro (gntrcd)',
    ingestion_day INT COMMENT 'Día lógico de partición'
)
PARTITIONED BY (
    ingestion_year INT COMMENT 'Año lógico de partición',
    ingestion_month INT COMMENT 'Mes lógico de partición'
)
COMMENT 'Tabla temporal de contabilidad para conciliación de transporte'
STORED AS PARQUET;
--COMPUTE STATS proceso.conc_transporte_temp_contabilidad;

--los comprobantes que sube el usuario desde la interfaz
CREATE TABLE proceso.comprobantes_conc_transporte_manual (
  tarjeta_td STRING,
  cedula STRING,
  empresa STRING,
  tarjeta_transporte STRING,
  fecha STRING,
  valor BIGINT,
  cod_rechazo INT,
  descripcion STRING,
  estado STRING,
  naturaleza INT,
    ingestion_day STRING
)
PARTITIONED BY (
  ingestion_year STRING,
  ingestion_month STRING
  
)
STORED AS PARQUET;
--COMPUTE STATS proceso.comprobantes_conc_transporte_manual;

CREATE TABLE proceso.conc_transporte_temp_pendientes_detalle (
  origen STRING,
  fecha_proceso STRING,
  fecha_trx STRING,
  documento STRING,
  nombre STRING,
  nro_cuenta STRING,
  tipo_cuenta STRING,
  codigo_trx STRING,
  naturaleza STRING,
  nro_rastreo STRING,
  valor DOUBLE,
  descripcion STRING,
  serie_tarjeta STRING,
  ingestion_day INT
)
PARTITIONED BY (
  ingestion_year INT,
  ingestion_month INT
  
)
STORED AS PARQUET;
--COMPUTE STATS proceso.conc_transporte_temp_pendientes_detalle;



CREATE TABLE proceso.conc_transporte_temp_mala_calidad (
  origen STRING, 
    fecha_proceso STRING, 
    fecha_trx STRING, 
    fecha_contable STRING, 
    documento STRING, 
    nombre STRING, 
    nro_cuenta STRING, 
    tipo_cuenta STRING,
    tarjeta_transporte STRING,
    codigo_trx STRING,
    valor DOUBLE,
    descripcion STRING,
    ingestion_day INT
)
PARTITIONED BY (
  ingestion_year INT,
  ingestion_month INT
  
)
STORED AS PARQUET;
--COMPUTE STATS proceso.conc_transporte_temp_mala_calidad;



--DROP TABLES:
DROP TABLE IF EXISTS proceso.conc_transporte_temp_pagos_cta_banco;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_depositos;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_pagos;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_usos_sustentacionP;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_marcaciones;

DROP TABLE IF EXISTS proceso.comprobantes_conc_transporte;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_contabilidad;

DROP TABLE IF EXISTS proceso.comprobantes_conc_transporte_manual;

DROP TABLE IF EXISTS proceso.conc_transporte_temp_pendientes_detalle;



-- ///////////////RECHAZOS ///////////////////////////

CREATE TABLE proceso.conc_transporte_temp_p_g (
  tipo_fecha STRING, -- SOLO puede ser FECHA_CONSULTA, FECHA_CORTE, FECHA_FUERA_TEMPORALIDAD
  fecha STRING,
  registro INT,
  ingestion_day INT
)
PARTITIONED BY (
  ingestion_year INT,
  ingestion_month INT
  
)
STORED AS PARQUET;
--COMPUTE STATS proceso.conc_transporte_temp_p_g;



-- CREATE TABLE proceso.conc_transporte_temp_depositos_rechazos (
  
-- ) PARTITIONED BY (ingestion_year INT, ingestion_month INT);
-- STORED AS PARQUET;


-- CREATE TABLE proceso.conc_transporte_temp_recuperaciones ( --TODO:

-- )

CREATE TABLE proceso.conc_transporte_temp_hist_rechazos(
  origen STRING,
  fecha_proceso DECIMAL(8,0),
  fecha_trx DECIMAL(8,0),
  dias DECIMAL(5,0),
  intentos DECIMAL(5,0),
  msg_error STRING,
  documento DECIMAL(15,0),
  nombre STRING,
  nro_cuenta DECIMAL(11,0),
  tipo_cuenta STRING,
  tarjeta_banco DECIMAL(16,0),
  tarjeta_trans STRING,
  codigo_trx STRING,
  valor DECIMAL(15,2),
  estado STRING,
  descripcion_estado STRING,
  observacion STRING,
  ingestion_day INT
) PARTITIONED BY (ingestion_year INT, ingestion_month INT)
STORED AS PARQUET;
--COMPUTE STATS proceso.conc_transporte_temp_hist_rechazos;




DROP TABLE IF EXISTS proceso.conc_transporte_temp_mala_calidad;

```

</details>

---

## Pasos para la Instalación y Ejecución del Repo

Es necesario para la implementacion de este Repo contar con los siguientes permisos :

* Usuario SAS/LZ
* Permisos VPN ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=12021&ObjectID=12021&NspPath=&searchIn=&searchInstr=)) , Formato A ([Ver Comunidad JOIN](https://bancolombia.sharepoint.com/teams/ComunidadJoin525/WikiJOIN/Inicio.aspx))
* Debe contar con aceso a la Fuentes ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11291&ObjectID=11291&NspPath=&searchIn=&searchInstr=))
* Debe contar con create external table ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11291&ObjectID=11291&NspPath=&searchIn=&searchInstr=))
* Software Git Bash ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11036&ObjectID=11036&NspPath=&searchIn=&searchInstr=))
* Tener Instalado ODBC_Impala ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=10942&ObjectID=10942&NspPath=&searchIn=&searchInstr=))

#### Instalación (Calendarizable / No calendarizable):

* 1. Crear ambiente virtual dentro de la carpeta del proyecto

  > pip install virtualenv (si no lo tiene instalado)
  > virtualenv venv
  >
* 2. Luego debe activar el entorno virtual

  > .\venv\Scripts\activate
  >
* 3. Instalar librerias (Calendarizable )
  >  pip install -e .

  > pip install an0010001-conc-transportes # si no funciona la de arriba
  >

---

## Ejecución

Si se trabaja con un ambiente virtual, se debe activar primero. [**Más información sobre el uso de ambientes virtuales**](https://dev.azure.com/GrupoBancolombia/Vicepresidencia%20de%20Innovaci%C3%B3n%20y%20Transformaci%C3%B3n%20Digital/_wiki/wikis/Vicepresidencia-de-Innovaci%C3%B3n-y-Transformaci%C3%B3n-Digital.wiki/20351/Sobre-el-uso-de-ambientes-virtuales-Python-3.5).

*Se debe ejecutar el siguiente comando:*

```
python -m an0010001_conc_transportes.ejecucion
```

Para efectos de la generación de logs para la calendarización se pueden indicar los parámetros directamente en los siguientes comandos.

*Logs de estabilidad:*

```
python -m an0010001_conc_transportes.ejecucion --lest
```

*Logs de compilación:*

```
python -m an0010001_conc_transportes.ejecucion --lcomp -pl [porcentaje]
```

En estos comandos para la calendarización el parámetro ``lt`` hace referencia al tipo de log, estabilidad ``est`` o compilación ``cmp``. Cabe resaltar que, si se va a generar un log de compilación, se requiere también el parámetro ``pl`` que hace referencia al porcentaje límite de datos que se toma de las tablas insumo para dicha ejecución (valor entero entre 1 y 100). De igual manera, si se habilita tanto el log de estabilidad o el de compilación, la carpeta para almacenar los logs generados será ``logs_calendarizacion`` y para otros casos la carpeta será ``logs``; en ambos casos se creará la carpeta en el directorio de trabajo actual.

Adicionalmente, con el fin de abreviar los comandos de ejecución, se habilitó utilizar el nombre del paquete (con guiones bajos) directamente para reemplazar la sintáxis de módulos de python; lo cuál permite sustituir la expresión ``python -m an0010001_conc_transportes.ejecucion`` por ``an0010001_conc_transportes`` en cada comando de ejecución si así lo desea.

---

## Prerrequisitos

El paquete ha sido generado para la versión de Python
	``3.9``
. Las librerías o paquetes necesarios para la ejecución son:

- `orquestador2>=1.2.2`
- `vspc-config-utils`
- `vspc_respaldo_logs`
- `master-validation`

---

## Varables de configuración en el config.json

tenemos "enmascarado": true (es para que las zonas las tome como proceso enmascardo, si es false las toma como las originales), "input_dev" (toma el input de tablas en excel, si no las toma de la LZ): true, "output_dev": true (las tablas de escritura o las deja en un excel - true o las deja  en la LZ), "debug":true(es un to_excel para los procesos intermedios).
