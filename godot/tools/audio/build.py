"""Run with OPENBLAS_NUM_THREADS=1 python tools/audio/build.py."""
import bank
import importlib

if __name__ == '__main__':
    for part in ['arms','actors','props','magic','music','fun','attractions','slide','spells2','deck']:
        print('Baking',part,flush=True)
        importlib.import_module(part).build()
    bank.publish()
