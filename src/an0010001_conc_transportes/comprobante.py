from .sustentacion_pagos import SustentacionP
from datetime import timedelta, date
import pandas as pd


class Comprobante(SustentacionP):
    def __init__(self, **kwargs):
        kwargs.update({"nombre_carpeta": "comprobante", "archivo_usos": "usos_comprobante"})
        super().__init__(**kwargs)
    
    def actualizar_fechas(self):
        #self.params = self.getPayload()
        fechas = self.scheduler.fn_fechas_comprobante()
        self.params.update(fechas)
        self.setPayload(self.params)

    def _control_comprobante_acumulado(self):
        self.params["fecha_revisar"] = date(int(self.params["year"]), int(self.params["month"]), int(self.params["day"])) - timedelta(days=1)
        comprobante_ant = self.hp.obtener_dataframe_archivo(self._unir_ruta("comprobante_validar"), params=self.params)
         
        while len(comprobante_ant["gntram"]) < 1:
            self.params["fecha_revisar"] -= timedelta(days=1)
            comprobante_ant = self.hp.obtener_dataframe_archivo(self._unir_ruta("comprobante_validar"), params=self.params)

        self.log.info(f"ultimo comprobante con saldo diferente de cero, su monto fue de: {comprobante_ant['gntram']}")

    def consultar_comprobantes_pasados(self):
        comprobantes_pasados = self.hp.obtener_dataframe_archivo(self._unir_ruta("comprobantes_acumulados_pasados"), params=self.params)
        self.debug.imprimir_dataframe_excel(comprobantes_pasados, f"comprobantes_pasados_{self.params['fecha_num']}.xlsx")
        self.usos = pd.concat([self.usos, comprobantes_pasados], ignore_index=True)
        #TODO: Subir esta información como comprobantes_conc_transporte en la LZ

    

