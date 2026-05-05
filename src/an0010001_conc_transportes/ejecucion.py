"""
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-- Vicepresidencia de Servicios para los Clientes
-----------------------------------------------------------------------------
-- Fecha Creación: 20260420
-- Última Fecha Modificación: 20260420
-- Autores: jhagalea
-- Últimos Autores: jhagalea
-- Descripción: Script de ejecución de la rutina
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
"""
import os
import json
import warnings
import importlib
import pandas as pd
from datetime import datetime

from orquestador2.orquestador2 import Orchestrator
from master_validation import Master_val
from vspc_respaldo_logs import Respaldo_logs
from vspc_config_utils.envio import EnvioCorreos

#from an0010001_conc_transportes.etl import Etl
from src.an0010001_conc_transportes.sustentacion_pagos import SustentacionP
from an0010001_conc_transportes.comprobante import Comprobante
#from an0010001_conc_transportes.preprocesador import Preprocesador
from an0010001_conc_transportes.utils import actualizar_fechas_ejecucion, leer_argumentos_command_line, establecer_logs, registrar_plataforma_ejecucion, registrar_versiones_librerias

warnings.simplefilter(action='ignore', category=UserWarning)

def ejecutar(args):
    """
    Función que define la secuencia lógica requerida para
    la ejecución de los componentes que integran
    la base calendarizable
    """
    # Fecha/hora inicio ejecución
    start = datetime.now()
    warnings.resetwarnings()

    #Manejo de rutas
    if __package__:
        ruta_static = str(importlib.resources.files(__package__).joinpath('static/'))
        ruta_config = str(importlib.resources.files(__package__).joinpath('static/config.json'))
    else:
        ruta_static = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'static')
        ruta_config = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'static/config.json')
    ruta_ctrl = os.path.join(os.path.abspath(ruta_static), "xlsx", "conctranspor_ctrl_masterval_transportes.xlsm")
    df = pd.read_excel(ruta_ctrl,index_col=False)

    with open(ruta_config, 'r') as f:
        config = json.load(f)

    excepcion = ""
    nom_proyecto = config["global"]["parametros_lz"]["nom_proyecto"]
    kw = establecer_logs(args.lcomp, args.lest, ruta_static, config)
    kw["fecha_arg"] = args.pruebas
    
    steps = [ SustentacionP(**kw), Comprobante(**kw)] 
    orquestador = Orchestrator(nom_proyecto, steps, **kw)
    

    mv = Master_val(
            ruta_config = ruta_config,
            df_input=df,
            helper=orquestador.helper,
        )
    try:

        registrar_plataforma_ejecucion(orquestador.globalConfig, orquestador.log)
        registrar_versiones_librerias(orquestador.log, filtrar=False)

        if mv.activar:
            if mv.insumo():
                orquestador.ejecutar()
            else:
                orquestador.log.error("Insumos con mala calidad")
        else:
            orquestador.ejecutar()
    except Exception as e:
        excepcion = e
        orquestador.log.error(msg = e)
        raise e
    finally:
        # Instanciar el respaldo de logs
        tipo_zona = "enmas" if config["global"]["parametros_lz"].get("enmascarado") else "prod"
        zona_p = config["global"]["parametros_lz"]["zonas"][tipo_zona]["zn_p"]
        zona_r = config["global"]["parametros_lz"]["zonas"][tipo_zona]["zn_r"]
        
        rl = Respaldo_logs(orquestador=orquestador,ruta_config=ruta_config, helper=orquestador.helper, cloud=True, zona_p=zona_p, zona_r=zona_r)
        #TODO: Descomentar para repaldo, por ahora lo quito para que ejecute bien y no se demore tanto
        # rl.ejecutar_respaldo(soporte = True, config_json = True, inicio = start, error = excepcion)
        # Enviar correos
        envio = EnvioCorreos(
            ruta_config = ruta_config,
            instancias = [mv, rl]
        )
        # TODO: Descomentar para enviar correos
        #envio.enviar_correo()

if __name__ == '__main__':
    """
    Condición que permite obtener parámetros y ejecutar
    la lógica del presente archivo(archivo principal)
    """
    args = leer_argumentos_command_line()
    actualizar_fechas_ejecucion(args.f)
    ejecutar(args)