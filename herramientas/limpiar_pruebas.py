"""Borra lo que dejan medir y bateria si se cortan a medias.

Borra fs_medir*.nut y fs_bat*.nut en scripts/vscripts, y fs_medir*.cfg y fs_bat*.cfg en cfg. Con el
juego abierto, antes para la prueba y devuelve los ajustes que cambian (bots, municion, director,
especiales, trucos); con --cerrar, ademas, cierra el juego.
"""

import argparse
import time

from juego import Juego, escribir_ascii, esperar_cierre, juego_abierto

# try: puede que una de las dos pruebas no este cargada.
PARAR = ("script try { FSBStop() } catch (e) {}\r\nscript try { FSMStop() } catch (e) {}\r\n"
         "sb_stop 0\r\nsb_all_bot_game 0\r\nsv_infinite_ammo 0\r\ndirector_no_specials 0\r\n"
         "director_start\r\nsv_cheats 0\r\n")


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py limpiar", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--cerrar", action="store_true", help="cierra también el juego")
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2")
    args = ap.parse_args(argv)
    game = Juego(args.juego)

    if juego_abierto():
        escribir_ascii(game.cfg / "fs_medir_limpiar.cfg", PARAR + ("quit\r\n" if args.cerrar else ""))
        game.enviar("fs_medir_limpiar.cfg")
        if args.cerrar:
            print("Juego cerrado." if esperar_cierre(30) else "El juego sigue abierto tras 30 s.")
        else:
            time.sleep(3)
            print("Prueba parada; el juego sigue abierto.")
    elif args.cerrar:
        print("El juego no está abierto.")

    left = [f for d, pats in ((game.vscripts, ("fs_medir*.nut", "fs_bat*.nut")), (game.cfg, ("fs_medir*.cfg", "fs_bat*.cfg")))
            for p in pats for f in sorted(d.glob(p))]
    for f in left:
        f.unlink(missing_ok=True)
    print("Borrados: " + ", ".join(f.name for f in left) if left else "No quedaban archivos de prueba.")
