""" Setup file """
from setuptools import setup
import versioneer


setup(    
    name = 'an0010001-conc-transportes',
    version=versioneer.get_version(),
    cmdclass=versioneer.get_cmdclass(),
)
