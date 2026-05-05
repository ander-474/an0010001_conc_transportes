import os
import pandas as pd
from orquestador2.step import Step
from vspc_config_utils import Config_utils
from .utilidades import Debug, Scheduler

class Conciliador(Step):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.fecha_arg = kwargs["fecha_arg"]
        self.archivo_usos = kwargs["archivo_usos"]
        self.nombre_carpeta = kwargs["nombre_carpeta"]
        self.scheduler = Scheduler(self.fecha_arg)# fecha que puede ver en rgumento del command line

    def cargar_configuracion(self):
        # se ajusta el parametro de zonas dependiendo del parametro enmascarado
        self.params["zonas"] = self.params["zonas"]["enmas"] if self.params["enmascarado"] else self.params["zonas"]["prod"]

        # actualizamos esos parametros y luego los borramos
        self.params.update(self.params["zonas"])
        self.params.update(self.params["tablas"])
        self.params.pop("tablas")
        self.params.pop("zonas")
        # actualizamos los parametros de fecha segun si es en pruebas o no
        if self.fecha_arg:
            self.params.update({"year": self.fecha_arg[0:4], "month": self.fecha_arg[4:6], "day": self.fecha_arg[6:8]}) #20260301
            self.params.update({"fecha_num": int(self.fecha_arg)})
            self.log.info(f"Fecha del argumento: {self.fecha_arg}")

    def _unir_ruta(self, nombre):
        return os.path.join(self.getSQLPath(), f"{self.nombre_carpeta}/{nombre}.sql")

    def extract_info_usos(self):
        self.usos = self.hp.obtener_dataframe_archivo(self._unir_ruta(self.archivo_usos), params=self.params)
        self.debug.imprimir_dataframe_excel(self.usos, f"{self.archivo_usos}_{self.params['fecha_num']}.xlsx")
        # self.cdlz.load_df_lz( # TODO: Descomentar
        #     df = self.usos,
        #     tabla = f"{self.archivo_usos}_{self.params['fecha_num']}",
        #     zona_p = self.params['zn_p'],
        #     zona_r = self.params['zn_r']
        # )

    def validar_calidad_usos(self):
        self.log.info("Validando calidad de usos")
        if ((self.usos["documento"].isna()).any() or (self.usos["documento"] == 0).any()):

            self.log.info("Hay documentos con valor 0")
            self.hp.ejecutar_archivo(self._unir_ruta("docs_cero"), params=self.params)

        elif ((self.usos["nro_cuenta"].isna()).any() or (self.usos["nro_cuenta"] == 0).any()):

            self.log.info("No hay numeros de cuenta. Realizando el cruce con el MAE con nro de documento")
            self.hp.ejecutar_archivo(self._unir_ruta("mae_completo"), params=self.params)

        else:
            self.log.info("Datos completos de usos")
        # se recupera de nuevo el dataframe con todas las columnas de datos faltantes
        self.usos = self.hp.obtener_dataframe_archivo(self._unir_ruta("usos"), params=self.params)
        self.debug.imprimir_dataframe_excel(self.usos, f"usos_sustentacion_{self.params['fecha_num']}.xlsx")

        self.log.info("Realizando la consulta y bajada de informacion de las tablas de depositos")

    def marcacion(self):
        self.log.info("Realizando la marcacion de documentos con su tipo de transaccion - Agrupando consumos por cliente")

        self.dtrnp = self.params["dtrnp"]
        self.dreco = self.params["dreco"]
        usos_agrupado = self.usos.groupby(["documento", "fecha_proceso", "tarjeta_transporte","codigo_trx"], as_index=False)["valor"].sum()
        self.debug.imprimir_dataframe_excel(usos_agrupado, f"usos_agrupado_{self.params['fecha_num']}.xlsx")
        #dtrnp_agrupado = self.dtrnp.groupby(["documento", "fecha_proceso", "nro_cuenta","tipo_cuenta", "codigo_trx"], as_index=False)["valor"].sum()
        #self.debug.imprimir_dataframe_excel(dtrnp_agrupado, f"dtrnp_agrupado_{self.params['fecha_num']}.xlsx")

        usos_agrupado.sort_values("documento", inplace=True)
        self.dtrnp.sort_values("documento", inplace=True)
        self.dreco.sort_values("documento", inplace=True)
        usos_agrupado.insert(2,"marcacion",[None]*len(usos_agrupado))
        pendientes = pd.DataFrame(columns=usos_agrupado.columns)
        for index, row in usos_agrupado.iterrows():
            valor_saldar = row["valor"]
            cliente_dtrnp = self.dtrnp[self.dtrnp["documento"] == row["documento"]].copy()
            cliente_dreco = self.dreco[self.dreco["documento"] == row["documento"]].copy()
            i, j = 0, 0
            marcacion_dtrnp = ""
            marcacion_dreco = ""
            while (len(cliente_dtrnp) > 0 or len(cliente_dreco) > 0) or valor_saldar != 0:
                if len(cliente_dtrnp) > 0:
                    marcacion_dtrnp += f"DTRNP{cliente_dtrnp.iloc[0]['codigo_trx']}{cliente_dtrnp.iloc[0]['valor']} | "
                    valor_saldar -= cliente_dtrnp.iloc[0]['valor']
                    cliente_dtrnp.drop(cliente_dtrnp.index[0], inplace=True)
                    
                elif len(cliente_dreco) > 0:
                    marcacion_dreco += f"DRECO{cliente_dreco.iloc[0]['codigo_trx']}{cliente_dreco.iloc[0]['valor']} | "
                    valor_saldar -= cliente_dreco.iloc[0]['valor']
                    cliente_dreco.drop(cliente_dreco.index[0], inplace=True)
                    
                else:
                    if len(marcacion_dtrnp) > 0:
                        usos_agrupado.loc[index,"marcacion"] = marcacion_dtrnp
                    elif len(marcacion_dreco) > 0:
                        usos_agrupado.loc[index,"marcacion"] = marcacion_dreco
                    else:
                        # pd.concat with DataFrame needs list or frame, row is a Series
                        pendientes = pd.concat([pendientes, pd.DataFrame([row])], ignore_index=True)
                        pendientes.loc[len(pendientes)-1, "marcacion"] = f"PENDIENTE {valor_saldar}"
                    valor_saldar = 0 # break the infinite loop
        usos_marcados = pd.concat([usos_agrupado, pendientes], ignore_index=True)
        # self.cdlz.load_df_lz( # TODO: Descoementar
        #     df = usos_marcados,
        #     tabla = f"conc_transporte_usos_marcados_{self.params['fecha_num']}",
        #     zona_p = self.params['zn_p'],
        #     zona_r = self.params['zn_r']
        # )

    def ejecutar(self):
        self.setGlobalConfig(self.initGlobalConfiguration())
        self.params = self.getGlobalConfiguration()["parametros_lz"]
        nube = self.getGlobalConfiguration()["nube"]
        self.hp = self.getHelper()
        self.sp = self.getSparky()
        self.debug = Debug(config=self.params, ruta = self.getFolderPath(), log=self.log)
        #self.hp.usuar = self.getGlobalConfiguration().get("username", "jhagalea") # solo es porque mi pc tiene otro usuario al de la LZ
        self.cdlz = Config_utils(sparky= self.sp, cloud=nube, ruta_config=self.getFolderPath())     
        self.executeTasks()