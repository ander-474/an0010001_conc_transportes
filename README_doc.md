# Conciliación de Transportes (AN0010001)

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


Como realizar los queries para la construccion de las tablas donde vamos a escribir los resultados:
Para **CONC_TRANSPORTE_TEMO_PAGOS_CTA_BANCO:**

```
CREATE TABLE proceso_enmascarado.conc_transporte_temp_pagos_cta_banco (
    origen                 STRING,
    fecha_proceso          DECIMAL(8,0),
    fecha_trx              STRING,
    fecha_contable         STRING,
    documento              DECIMAL(16,0),
    tarjeta_transporte     STRING,
    codigo_trx             STRING,
    valor                  DECIMAL(7,0),
    descripcion            STRING,
    ingestion_day          INT
)
PARTITIONED BY (
    ingestion_year         INT,
    ingestion_month        INT
)
STORED AS PARQUET;
```
