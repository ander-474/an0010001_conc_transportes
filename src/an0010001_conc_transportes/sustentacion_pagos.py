from datetime import date, datetime, timedelta
from .conciliador import Conciliador
import pandas as pd
import os
# from utilidades import ConsultarTablas
# INSERT OVERWRITE TABLE {zona_r}.{t_tabla_temp} PARTITION (year = {year}, month = {month})
class SustentacionP(Conciliador):
    """
    Step del orquestador que verifica los pagos ACH cruzados con la base de origen.
    Audita los estados de pago devueltos por el banco (Rechazos o Envíos fallidos).

    Ejemplo de instanciación:
        step_sustentacion = SustentacionP(**kwargs_orquestador)
    """
    def __init__(self, **kwargs):
        kwargs.setdefault("nombre_carpeta", "sustentacionP")
        kwargs.setdefault("archivo_usos", "usos")
        super().__init__(**kwargs)

    def actualizar_fechas(self):
        fechas = self.scheduler.fn_fechas_sustentacion()
        self.params = self.getPayload()
        self.params.update(fechas)

    def extract_info_gldytd(self):
        self.log.info("Realizando la consulta al GLDYTD")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="contabilidad"), params=self.params)
        self.log.info("GLDYTD ejecutado exitosamente")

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
        self.log.info("Realizando la validacion de pagos")
        self.estado_pago = "ok"
        pagos = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="validar_data_pagos"), params=self.params)
        pagos_con_error = pagos[~pagos["estado_pago"].isin(["E", "P"])]
        if not pagos_con_error.empty:
            self.estado_pago = "R"
            self.enviar_reporte.enviar(
                        df = pagos_con_error,
                        tipo_mensaje = "error",
                        mensaje = "No fueron procesados correctamente los pagos",
                        asunto = "Error en la validacion de pagos - an0010001-conc-transportes"
                )
        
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

        self.log.info(
            f"Última fecha con registros encontrada: "
            f"{fecha_encontrada.strftime('%Y%m%d')}"
        )
        
        self.__traer_datos_acumulados(fecha_encontrada)

        if self.estado_pago == "R":
            self.log.info("Hay pagos devueltos, acumulando ultimo pago")
            self.__traer_datos_acumulados(fecha_encontrada - timedelta(days=1))
            
            




