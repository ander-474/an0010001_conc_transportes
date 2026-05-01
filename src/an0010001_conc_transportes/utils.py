import os
import json
import argparse
import importlib
import importlib.metadata
from datetime import datetime
from getpass import getuser
from vspc_config_utils.config_utils import Config_utils


def actualizar_fechas_ejecucion(fecha):
    ruta_config=str(importlib.resources.files(__package__).joinpath('static/config.json'))
    with open(ruta_config, 'r+') as file:
        data = json.load(file)

        data['global']['parametros_lz']['fecha_num'] = int(fecha.strftime('%Y%m%d'))
        data['global']['parametros_lz']['year'] = fecha.year
        data['global']['parametros_lz']['month'] = fecha.month
        data['global']['parametros_lz']['day'] = fecha.day

        file.seek(0)

        json.dump(data, file, indent=4)

        file.truncate()


def leer_argumentos_command_line():

    parser = argparse.ArgumentParser()

    parser.add_argument("--p", "--subir-tabla", action='store_true', help="Subir tabla xlsx")
    parser.add_argument("--f", "--fecha", type=lambda s: datetime.strptime(s, '%Y%m%d').date(), default=datetime.now().date(), help="Fecha en formato yyyymmdd")
    parser.add_argument("--lcomp", action='store_true', help="Logs de compilacion")
    parser.add_argument("--lest", action='store_true', help="Logs de estabilizacion")
    parser.add_argument("--pruebas", type=str, help="Fecha de pruebas")

    args = parser.parse_args()

    return args


def establecer_logs(lcomp, lest, path, config):

    logs_path = os.path.join(path.split("src")[0], "logs")
    if not os.path.exists(logs_path):
        os.mkdir(logs_path)

    logs_c_path = os.path.join(path.split("src")[0], "logs_calendarizacion")
    if not os.path.exists(logs_c_path):
        os.mkdir(logs_c_path)

    kw = {}
    if lcomp:
        kw.update(config['global']['logs_calendarizacion']['compilacion'])
        kw["log_path"] = logs_c_path
    elif lest:
        kw.update(config['global']['logs_calendarizacion']['estabilidad'])
        kw["log_path"] = logs_c_path

    return kw

def subir_df(sp, df, tabla, zona_r):
    c_util = Config_utils(sparky=sp)
    c_util.load_df_lz(df=df,tabla = tabla, zona_r=zona_r)
    return True


def registrar_plataforma_ejecucion(config, logger) -> None:
    """
    Registra en el log la plataforma de ejecución y el ambiente en el que se está ejecutando.

    Args:
        config (dict): Configuración global del orquestador.
        logger (Logger): Logger del orquestador (sparky o helper).
    """
    plataforma = "LZ"
    if "cdp_endpoint" in config and config.get("nube") is True:
        plataforma = "CDP"
    logger.info(f"Plataforma de ejecución: {plataforma}")

    ambiente = "Local"
    username = config.get("username") or getuser()
    if username in ["srv_svccdp03", "srv_svchad02", "svchad02"]:
        ambiente = "Producción"
    logger.info(f"Ambiente de ejecución: {ambiente}")

    logger.info(f"Usuario conectado: {username}")


def registrar_versiones_librerias(logger, filtrar=False) -> None:
    """
    Registra en el log todas las librerías instaladas y sus versiones.

    Args:
        logger (Logger): Logger del orquestador (sparky o helper).
        filtrar (bool, optional): Si se desea filtrar las librerías principales. Defaults to False.
    """
    try:
        # Obtener todas las distribuciones instaladas
        all_distributions = importlib.metadata.distributions()

        if filtrar:
            pkg_principales = [
                "pandas",
                "numpy",
                "requests",
                "openpyxl",
                "paramiko",
                "pyodbc",
                "sparky-bc",
                "impala-helper",
                "ImpalaHelper",
                "vspc-config-utils",
                "vspc-respaldo-logs",
                "master-validation",
                "base-gen-bc",
                "monitoreo-indicadores",
                "data-report",
                "genia-ops",
                "conciliador-lz",
            ]
            # Filtrar solo las librerías principales
            pkg_instalados = []
            for dist in all_distributions:
                if dist.metadata["Name"].lower() in [pkg.lower() for pkg in pkg_principales]:
                    pkg_instalados.append(f"{dist.metadata['Name']}=={dist.version}")
        else:
            # Obtener todas las librerías instaladas
            pkg_instalados = [f"{dist.metadata['Name']}=={dist.version}" for dist in all_distributions]

        pkg_list = sorted(pkg_instalados)
        versiones = "\n ".join(pkg_list)
        logger.info(
            f"Versiones de dependencias instaladas en el ambiente de ejecución:\n   {versiones}\n"
        )
    except (ImportError, AttributeError, KeyError) as e:
        logger.warning(f"No se pudieron obtener las versiones de las librerías: {e}")
