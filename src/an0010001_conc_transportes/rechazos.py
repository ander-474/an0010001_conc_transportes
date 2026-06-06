from an0010001_conc_transportes.conciliador import Conciliador


class Rechazos(Conciliador):
    def __init__(self, **kwargs):
         kwargs.update({"nombre_carpeta": "rechazos", "archivo_usos": "usos_rechazos"})
         super().__init__(**kwargs)
         self.params = self.getPayload()

    def consulta_fecha_consulta(self):
        fechas = self.scheduler.fn_fechas_rechazos()
        self.params.update(fechas)
        print(f"[INFO] la configuracion es la siguiente: {self.params}")
        self.fecha_consulta = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="fecha_consulta"), params=self.params)

    def consulta_hist_rechazos(self):
        self.fecha_consulta = self.fecha_consulta.iloc[0,0]
        self.log.info(f"fecha_consulta: {self.fecha_consulta}")
        self.params.update({"fecha_consulta": self.fecha_consulta})
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="hist_rechazos"), params=self.params)

    