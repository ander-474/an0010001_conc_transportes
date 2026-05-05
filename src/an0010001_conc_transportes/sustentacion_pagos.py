from .conciliador import Conciliador
import pandas as pd
import os
# from utilidades import ConsultarTablas
# INSERT OVERWRITE TABLE {zona_r}.{t_tabla_temp} PARTITION (year = {year}, month = {month})
class SustentacionP(Conciliador):
    def __init__(self, **kwargs):
        kwargs.setdefault("nombre_carpeta", "sustentacionP")
        kwargs.setdefault("archivo_usos", "usos")
        super().__init__(**kwargs)

    def actualizar_fechas(self):
        fechas = self.scheduler.fn_fechas_sustentacion()
        self.params.update(fechas)

    def extract_info_gldytd(self):
        self.log.info("Realizando la consulta al GLDYTD")
        self.hp.ejecutar_archivo(self._unir_ruta("contabilidad"), params=self.params)
        self.log.info("GLDYTD ejecutado exitosamente")

    def extract_info_pagos(self):
        self.log.info("Realizando la consulta a pagos")
        self.hp.ejecutar_archivo(self._unir_ruta("pagos"), params=self.params)
        self.log.info("Pagos ejecutado exitosamente")

    def extract_info_depositos(self):
        #TODO: cambiar los SQL de create table a selects
        self.log.info("Consultando DTRNP")
        self.dtrnp = self.hp.obtener_dataframe_archivo(self._unir_ruta("dtrnp"), params=self.params)
        self.log.info("DTRNP ejecutado exitosamente")
        self.log.info("Consultando DRECO")
        self.dreco = self.hp.obtener_dataframe_archivo(self._unir_ruta("dreco"), params=self.params)
        self.log.info("DRECO ejecutado exitosamente")
        self.params.update({"dtrnp": self.dtrnp, "dreco": self.dreco})
        self.setPayload(self.params)



