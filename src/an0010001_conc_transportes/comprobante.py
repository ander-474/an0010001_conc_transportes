from an0010001_conc_transportes.conciliador import Conciliador
from datetime import datetime, timedelta, date
from .motor_conciliacion import ejecutar_conciliacion
import pandas as pd


class Comprobante(Conciliador):
    """
    Step del orquestador encargado de auditar la cuenta contable (GLDYTD)
    para asegurar que el saldo cuadre con los depósitos financieros (DTRNP/DRECO).
    
    Ejemplo de instanciación:
        step_comprobante = Comprobante(**kwargs_orquestador)
    """

    def __init__(self, **kwargs):
        kwargs.update({"nombre_carpeta": "comprobante", "archivo_usos": "usos_comprobante"})
        super().__init__(**kwargs)
    
    def actualizar_fechas(self):
        self.params = self.getPayload()
        

    def control_comprobante_acumulado(self):
        """
        Verifica el saldo de días anteriores en `GLDYTD`. Retrocede día por día 
        hasta encontrar un saldo diferente de cero que necesite acumulación.
        """
        fecha_revisar = date(int(self.params["year"]), int(self.params["month"]), int(self.params["day"])) - timedelta(days=1)
        max_retries = 10
        while True:
            self.params["fecha_revisar"] = fecha_revisar.strftime('%Y%m%d')
            
            comprobante_ant = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="comprobante_validar"), params=self.params)
            if not comprobante_ant.empty:
                break

            if max_retries == 0:
                self.log.info("No se encontraron comprobantes para la fecha")
                break
            max_retries -= 1

            self.log.info(f"No se encontraron comprobantes para la fecha {self.params['fecha_revisar']}, retrocediendo fecha")
            fecha_revisar -= timedelta(days=1)

        self.log.info(f"ultimo comprobante con saldo diferente de cero, con fecha: {comprobante_ant['gndttr']}")

    def consultar_comprobantes_pasados(self):
        if int(self.params['fecha_revisar']) < int(self.params['fecha_ayer']):
            fecha_revisar = datetime.strptime(self.params.get("fecha_revisar"), "%Y%m%d").date()
            fecha_ayer = datetime.strptime(self.params.get("fecha_ayer"), "%Y%m%d").date()
            anio_revisar = fecha_revisar.year
            anio_ayer = fecha_ayer.year
            if fecha_revisar.year != fecha_ayer.year:
                anio = (anio_revisar, anio_ayer)
            else:
                anio = (anio_revisar)
            mes_revisar = fecha_revisar.month
            mes_ayer = fecha_ayer.month
            if fecha_revisar.month != fecha_ayer.month:
                mes = (mes_revisar, mes_ayer)
            else:
                mes = (mes_revisar)
            self.params.update({"anio": anio, "mes": mes})
            self.log.info(f"Realizando la consulta de comprobantes desde el dia {self.params['fecha_revisar']}")
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="comprobantes_acumulados_pasados"), params=self.params)
        else:
            self.log.info("Los comprobantes estan al día")


    def marcacion(self):
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="unificar_usos_depo", carpeta=self.general), params=self.params)
        df = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="descargar_usos_depo", carpeta=self.general), params=self.params)
        df.to_excel("usos_depo_unificados.xlsx", index=False)
        #df = pd.read_excel("usos_depo_unificados.xlsx")
        print("Parámetros: ",self.params)
        conciliados, pendientes = ejecutar_conciliacion(df[~df['origen'].isin(['dreco'])])
        conciliados.to_excel('conciliados.xlsx', index=False)
        pendientes = pd.concat([pendientes, df[df['origen'].isin(['dreco'])]], ignore_index=True)
        pendientes.to_excel('pendientes.xlsx', index=False)
        
        
        partitions = dict()
        partitions = {"year": "int", "month": "int", "day": "int"}

        self.cdlz.load_df_lz(
            df= conciliados,
            zona_p='proceso', #cambia a tu zona de procesamiento
            zona_r=self.params.get("zn_r"),
            tabla="conc_transporte_temp_pagos_conciliados",
            partition=partitions
        )
        conciliados = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="validar_conciliados"), params=self.params)
        if conciliados.empty:
            raise RuntimeError("No se pudo cargar los conciliados a la LZ")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="insertar_conciliados"), params=self.params)
        self.cdlz.load_df_lz(
            df= pendientes,
            zona_p='proceso', #cambia a tu zona de procesamiento
            zona_r=self.params.get("zn_r"),
            tabla="conc_transporte_temp_pagos_pendientes",
            partition=partitions
        )
        pendientes = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="validar_pendientes"), params=self.params)
        if pendientes.empty:
            raise RuntimeError("No se pudo cargar los pendientes a la LZ")
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="insertar_pendientes"), params=self.params)

        
        #self.hp.ejecutar_archivo(self._unir_ruta(nombre="agrupaciones", carpeta=self.general), params=self.params)
        #self.hp.ejecutar_archivo(self._unir_ruta(nombre="match_conciliacion", carpeta=self.general), params=self.params)
        #self.hp.ejecutar_archivo(self._unir_ruta(nombre="marcacion", carpeta=self.general), params=self.params)
        #self.hp.ejecutar_archivo(self._unir_ruta(nombre="pendientes_detalle", carpeta=self.general), params=self.params)