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
# from vspc_config_utils.envio import EnvioCorreos

from an0010001_conc_transportes.utilidades import Credentials
from an0010001_conc_transportes.sustentacion_pagos import SustentacionP
from an0010001_conc_transportes.comprobante import Comprobante
from an0010001_conc_transportes.rechazos import Rechazos
from an0010001_conc_transportes.utils import actualizar_fechas_ejecucion, leer_argumentos_command_line, establecer_logs, registrar_plataforma_ejecucion, registrar_versiones_librerias

warnings.simplefilter(action='ignore', category=UserWarning)

def cargar_configuracion():
    if __package__:
        ruta_static = str(importlib.resources.files(__package__).joinpath('static/'))
        ruta_config = str(importlib.resources.files(__package__).joinpath('static/config.json'))
    else:
        ruta_static = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'static')
        ruta_config = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'static/config.json')

    ruta_ctrl = os.path.join(
        os.path.abspath(ruta_static),
        "xlsx",
        "conctranspor_ctrl_masterval_transportes.xlsm"
    )
    cred = Credentials()
    user, psw = cred.obtener_credenciales()

    df = pd.read_excel(ruta_ctrl, index_col=False)

    with open(ruta_config, 'r') as f:
        config = json.load(f)

    return ruta_static, ruta_config, df, config, user, psw

def crear_orquestador(args, ruta_static, config, user, psw):
    kw = establecer_logs(args.lcomp, args.lest, ruta_static, config)
    kw["fecha_arg"] = args.pruebas
    kw["username"] = user
    kw["password"] = psw

    steps = [
        Comprobante(**kw),
        SustentacionP(**kw),
        Rechazos(**kw)
    ]

    nom_proyecto = config["global"]["parametros_lz"]["nom_proyecto"]

    return Orchestrator(nom_proyecto, steps, **kw)

def ejecutar_respaldo(orquestador, ruta_config, config, start, excepcion):
    tipo_zona = (
        "enmas"
        if config["global"]["parametros_lz"].get("enmascarado")
        else "prod"
    )

    zonas = config["global"]["parametros_lz"]["zonas"][tipo_zona]

    rl = Respaldo_logs(
        orquestador=orquestador,
        ruta_config=ruta_config,
        helper=orquestador.helper,
        cloud=True,
        zona_p=zonas["zn_p"],
        zona_r=zonas["zn_r"]
    )

    rl.ejecutar_respaldo(
        soporte=True,
        config_json=True,
        inicio=start,
        error=excepcion
    )

    return rl

def ejecutar(args):
    start = datetime.now()
    warnings.resetwarnings()

    ruta_static, ruta_config, df, config, user, psw = cargar_configuracion()

    orquestador = crear_orquestador(
        args,
        ruta_static,
        config,
        user,
        psw
    )

    mv = Master_val(
        ruta_config=ruta_config,
        df_input=df,
        helper=orquestador.helper,
    )

    excepcion = ""

    try:
        registrar_plataforma_ejecucion(
            orquestador.globalConfig,
            orquestador.log
        )

        registrar_versiones_librerias(
            orquestador.log,
            filtrar=False
        )

        if mv.activar and not mv.insumo():
            orquestador.log.error("Insumos con mala calidad")
        else:
            orquestador.ejecutar()

    except Exception as e:
        excepcion = e
        orquestador.log.error(msg=e)
        raise

    # finally:
    #     rl = ejecutar_respaldo(
    #         orquestador,
    #         ruta_config,
    #         config,
    #         start,
    #         excepcion
    #     )

    #     EnvioCorreos(
    #         ruta_config=ruta_config,
    #         instancias=[mv, rl]
    #     ).enviar_correo()

if __name__ == '__main__':
    """
    Condición que permite obtener parámetros y ejecutar
    la lógica del presente archivo(archivo principal)
    """
    args = leer_argumentos_command_line()
    actualizar_fechas_ejecucion(args.f)
    ejecutar(args)