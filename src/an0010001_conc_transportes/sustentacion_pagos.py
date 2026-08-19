from datetime import date, timedelta, datetime
import pandas as pd
from .conciliador import Conciliador


# from utilidades import ConsultarTablas
# INSERT OVERWRITE TABLE {zona_r}.{t_tabla_temp} PARTITION (year = {year}, month = {month})
class SustentacionP(Conciliador):
    """
    Step del orquestador que verifica los pagos ACH cruzados con la base de origen.
    Audita los estados de pago devueltos por el banco (Rechazos o Envíos fallidos).

    Ejemplo de instanciación:
        step_sustentacion = SustentacionP(**kwargs_orquestador)
    """
    MOV_CONTA = "mov_cont_pagos"

    def __init__(self, **kwargs):
        kwargs.setdefault("nombre_carpeta", "sustentacionP")
        kwargs.setdefault("archivo_usos", "usos")
        super().__init__(**kwargs)

    def actualizar_fechas(self):
        fechas =self.scheduler.fn_fechas_sustentacion()
        fechas["year_ayer"] = fechas["fecha_ayer"].year
        fechas["month_ayer"] = fechas["fecha_ayer"].month
        fechas["day_ayer"] = fechas["fecha_ayer"].day
        fechas["fecha_ayer"] = fechas["fecha_ayer"].strftime("%Y%m%d")
        self.params.update(fechas)
        self.setPayload(self.params)

    def extract_info_tarj(self):
        """
        Consulta los archivos maestro `TARJ` y `CTAS` para obtener el número de documento y 
        número de cuenta a partir de una tarjeta transporte
        """

        self.log.info("Consultando TARJ y CTAS")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="tarj_ctas", carpeta=self.general), params=self.params)
        self.log.info("TARJ y CTAS ejecutado exitosamente")

    def extract_info_pagos(self):
            self.log.info("Realizando la consulta a pagos")
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="pagos"), params=self.params)
            self.log.info("Pagos ejecutado exitosamente")

    def validar_pagos(self):
        """
        Verifica el campo `estado_pago` de la tabla de dispersiones (ACH).
        Si el pago no tiene un estado exitoso o en progreso ('E', 'P'), 
        acumula los errores y envía una alerta por correo a través de `EnviarReporte`.
        """
        pasos = [
            self.extract_info_tarj,
            self.extract_comun_usos,
            self.extract_info_usos,
            self.validar_calidad_usos,
            self.extract_info_pagos,
            self.validar_pagos,
            self.validar_pagos_acumulados,
            self.extract_info_depositos,
            self.extract_info_gldytd,
            self.control_mov_contable_pagos
        ]
        self.log.info("Realizando la validacion de pagos")
        self.estado_pago = "ok"
        pagos = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="validar_data_pagos"), params=self.params)
        # empieza la validacion si no encontramos pagos
        if pagos.empty:
            self.enviar_reporte.enviar(
                df = pagos,
                tipo_mensaje = "error",
                mensaje = f"No se encontraron registros de pagos para la fecha, por favor validar y corregir, el proximo reintento es a las {datetime.now() + timedelta(minutes=30)}",
                asunto = "Error en la validacion de pagos - an0010001-conc-transportes"
            )
            self.scheduler.fn_reintentos(self.params, self.getFolderPath(), pasos)

        self.scheduler.fn_limpiar_reintentos(self.getFolderPath())

        pagos_con_error = pagos[~pagos["estado_pago"].isin(["E", "P"])]
        if not pagos_con_error.empty:
            self.estado_pago = "R"
            self.enviar_reporte.enviar(
                        df = pagos_con_error,
                        tipo_mensaje = "error",
                        mensaje = "No fueron procesados correctamente los pagos",
                        asunto = "Error en la validacion de pagos - an0010001-conc-transportes"
                        )


    def validar_pagos_acumulados(self):
        """
        Busca si hay registros de pagos previos devueltos ('R'). 
        En caso afirmativo, vuelve a inyectarlos (acumularlos) para el ciclo actual.
        """
        self.log.info("Realizando la validacion de pagos acumulados")
        fecha_revisar = date(int(self.params["year"]), int(self.params["month"]), int(self.params["day"])) - timedelta(days=1)
        fecha_encontrada = None
        max_retries = 5
        while True:
            self.params["fecha_revisar"] = fecha_revisar.strftime('%Y%m%d')
            pagos_acumulados = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="validar_pagos_acumulados"), params=self.params)
            if not pagos_acumulados.empty:
                fecha_encontrada = fecha_revisar
                break
            if max_retries == 0:
                self.log.info("No se encontraron pagos para la fecha")
                break
            max_retries -= 1
            self.log.info(f"No se encontraron pagos para la fecha {self.params['fecha_revisar']}, retrocediendo fecha")
            fecha_revisar -= timedelta(days=1)
        if fecha_encontrada:
            self.log.info(
                f"Última fecha con registros encontrada: "
                f"{fecha_encontrada.strftime('%Y%m%d')}"
            )

            self.__traer_datos_acumulados(fecha_encontrada)

        if self.estado_pago == "R":
            self.log.info("Hay pagos devueltos, acumulando ultimo pago")
            self.__traer_datos_acumulados(fecha_encontrada - timedelta(days=1))

    def ultima_fecha_comprobante(self):
        """
        Verifica la última fecha de la última transaccion que no tiene comprobante automtico, es decir, esta pendeinte de ser conciliada
        """
        self.params["3_meses_partiton"] = self.scheduler.fn_3_meses()
        self.params["fecha_revisar"] = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="encontrar_fecha_comprobantes"), params=self.params).iloc[0,0]
        print("Ultima fecha de comprobante: ", self.params["fecha_revisar"])

    def extract_info_depositos(self):
        """
        Consulta las fuentes financieras `DTRNP` y `DRECO` extrayendo los DataFrames 
        necesarios para el cruce y cuadre contable.
        """
        if self.params["fecha_revisar"] is not None:
            print("self.fecha revisar es none")
            self.params["fecha_revisa_1"] = (
                datetime.strptime(
                    self.params["fecha_revisar"],
                    "%Y%m%d"
                ) - timedelta(days=2)
            ).strftime("%Y%m%d")
            self.params["fecha_revisa"] = (
                    datetime.strptime(
                        self.params["fecha_revisar"],
                        "%Y%m%d"
                    ) - timedelta(days=1)
            ).strftime("%Y%m%d")
        else:
            print("self fecha revisar es no none")
            self.params["fecha_revisa_1"] = (
                datetime.strptime(
                self.params["fecha_ayer"],
                "%Y%m%d"
                ) - timedelta(days=1)
            ).strftime("%Y%m%d")
        self.log.info("Consultando DTRNP")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="dtrnp", carpeta=self.general), params=self.params)
        self.log.info("DTRNP ejecutado exitosamente")
        self.log.info("Consultando DRECO")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="dreco", carpeta=self.general), params=self.params)
        self.log.info("DRECO ejecutado exitosamente")

    def __traer_datos_acumulados(self, fecha_revisar):
        self.log.info(
            f"Adicionando información de pagos desde "
            f"{fecha_revisar.strftime('%Y%m%d')}"
        )

        params = {
            **self.params,
            "fecha_revisar": fecha_revisar.strftime("%Y%m%d")
        }

        self.hp.ejecutar_archivo(
            self._unir_ruta(nombre="pagos_acumular"),
            params=params
        )

    


    def extract_info_gldytd(self):
            self.log.info("Realizando la consulta al GLDYTD")
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="contabilidad"), params=self.params)
            self.log.info("GLDYTD ejecutado exitosamente")


    def control_mov_contable_pagos(self):
        if self.params["fecha_revisar"] is not None:
            partitons_acumulados, dias_acumulados= self.scheduler.fn_fechas_acumuladas(self.params["fecha_revisar"])
        else:
            dias_acumulados = f"ingestion_year = {self.params['year_ayer']} AND ingestion_month = {self.params['month_ayer']} AND ingestion_day = {self.params['day_ayer']}"
            partitons_acumulados = f"year = {self.params['year_ayer']} AND month = {self.params['month_ayer']} AND day = {self.params['day_ayer']}"
        self.params.update({"dias_acumulados": dias_acumulados, "part_acumulados":partitons_acumulados})
        self.log.info("Realizando la validacion de movimientos contables de pagos")
        contabilidad = self.hp.obtener_dataframe_archivo(self._unir_ruta(carpeta = self.MOV_CONTA, nombre = "descargar_contabilidad"), params=self.params)
        lista_fechas = tuple(contabilidad["fecha_contable"].unique().tolist())
        usos = self.hp.obtener_dataframe_archivo(self._unir_ruta(carpeta = self.MOV_CONTA, nombre = "usos"), params=self.params)
        usos["fecha"] = pd.to_datetime(usos["fecha"])
        usos["fecha"] = usos["fecha"] - timedelta(days=1)
        usos["fecha"] = usos["fecha"].dt.strftime('%Y%m%d')
        self.params["lista_fechas"] = lista_fechas
        depositos = self.hp.obtener_dataframe_archivo(self._unir_ruta(carpeta = self.MOV_CONTA, nombre = "depositos"), params=self.params)
        comprobante = self.hp.obtener_dataframe_archivo(self._unir_ruta(carpeta = self.MOV_CONTA, nombre = "comprobante"), params=self.params)
        trx = pd.concat([usos, depositos, comprobante])
        trx["fecha"] = (
            trx["fecha"]
            .astype(str)
            .str.strip()
        )
        trx["descripcion"] = (
            trx["descripcion"]
            .astype(str)
            .str.normalize("NFKC")
            .str.upper()
            .str.strip()
            .str.replace(r"\s+", " ", regex=True)
        )
        trx["naturaleza"] = (
            trx["naturaleza"]
            .astype(str)
            .str.strip()
        )

        contabilidad["fecha"] = (
            contabilidad["fecha"]
            .astype(str)
            .str.strip()
        )
        contabilidad["descripcion"] = (
            contabilidad["descripcion"]
            .astype(str)
            .str.normalize("NFKC")
            .str.upper()
            .str.strip()
            .str.replace(r"\s+", " ", regex=True)
        )
        contabilidad["naturaleza"] = (
            contabilidad["naturaleza"]
            .astype(str)
            .str.strip()
        )
        trx["valor"] = trx["valor"].astype('int')
        contabilidad["valor"] = contabilidad["valor"].astype('int')
        trx = trx.rename(columns={"valor": "Resultados_Con"})
        contabilidad = contabilidad.rename(columns={"valor": "Movimiento_SAP"})
        df = contabilidad.merge(trx, on=["fecha", "descripcion", "naturaleza"], how="left", suffixes=("_SAP", "_Con"))
        
        # si vienen vacios llenarlos de ceros
        df["Resultados_Con"] = df["Resultados_Con"].fillna(0)
        df["Movimiento_SAP"] = df["Movimiento_SAP"].fillna(0)
        # calculamos la diferencia
        df["Diferencia"] = (
            df["Resultados_Con"]
            - df["Movimiento_SAP"]
        )
        print(df)

        df_diferencias = df.loc[
            df["Diferencia"].abs() > 0.0001
        ]

        if df_diferencias.empty:
            self.scheduler.fn_limpiar_reintentos(self.getFolderPath())
            self.log.info("No se encontraron diferencias entre los movimientos contables de pagos")
        else:
            self.log.info("Se encontraron diferencias entre los movimientos contables de pagos")
            pasos = [
                self.extract_info_tarj,
                self.extract_comun_usos,
                self.extract_info_usos,
                self.validar_calidad_usos,
                self.extract_info_pagos,
                self.validar_pagos,
                self.validar_pagos_acumulados,
                self.extract_info_depositos,
                self.extract_info_gldytd,
                self.control_mov_contable_pagos
            ]
            self.log.info("Enviando reporte")
            self.enviar_reporte.enviar(
                df = df.sort_values(by="Diferencia", ascending=False),
                tipo_mensaje = "error",
                mensaje = f"Se encontraron diferencias entre los movimientos contables de pagos, por favor revisar porque existe una desconciliación, el proximo reintento es a las {datetime.now() + timedelta(minutes=30)}",
                asunto = f"{date.today()} - Error en la validacion de movimientos contables de pagos - an0010001-conc-transportes"
            )

            self.scheduler.fn_reintentos(self.params, self.getFolderPath(), pasos)
            










