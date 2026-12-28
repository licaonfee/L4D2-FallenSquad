"""Que mide cada metrica de la bateria y de la medicion de dano.

Lo usan bateria.py (direccion y criterio de cada metrica) y graficos.py (titulo, unidad y explicacion
de cada panel). Una metrica nueva de bateria.nut se anade aqui: en META si tiene direccion o
criterio, y en TEXTO para que su grafico diga que mide.
"""

# Direccion y criterio: d = 1 mas es mejor, -1 menos es mejor, 0 sin direccion. Criterio sobre el
# peor valor (max/min) o la mediana (med), y rango [lo, hi] para todos los valores.
META = {
    "puertas.cruzadas_pct": {"d": 1, "min": 100}, "puertas.tiempo_cruce_s": {"d": -1},
    "puertas.tiempo_cruce_max_s": {"d": -1, "max": 10}, "puertas.protegidas_tocadas": {"d": -1, "max": 0},
    "puertas.sin_intentar": {"d": -1}, "puertas.atascados_al_aparecer": {"d": -1},
    "escalada.llegan_pct": {"d": 1}, "escalada.tiempo_subida_s": {"d": -1},
    "escalada.enganches_por_trepada": {"d": -1}, "escalada.cadaveres_colgados": {"d": -1, "max": 0},
    "retirada.atras_fuera_s": {"d": -1, "max": 6}, "retirada.atras_especiales_s": {"d": -1, "max": 6},
    "retirada.refugio_fuera_s": {"d": -1, "max": 6}, "retirada.refugio_especiales_s": {"d": -1, "max": 6},
    "retirada.especiales_bloqueados": {"d": 1, "min": 1}, "retirada.atras_van_al_refugio": {"d": 1, "min": 1},
    "retirada.refugio_desaparecen": {"d": 1, "min": 1}, "retirada.borrado_antes_vuelve_cola": {"d": 1, "min": 1},
    "retirada.borrado_despues_se_retira": {"d": 1, "min": 1},
    # Con director_special_respawn_interval en 45 s: se retiran a los 22,5 s y, sin donde esconderse,
    # se van a los 45 s sin contacto (ver SpecialGap y NoContact en fallen_squad/squad.nut).
    "retirada.sincontacto_retirada_s": {"d": 0, "lo": 22, "hi": 28},
    "retirada.sincontacto_fuera_s": {"d": -1, "max": 55},
    "parados.parados_por10min": {"d": -1, "med": 1}, "parados.sin_disparar_pct": {"d": -1},
    "parados.enganches": {"d": -1},
    "combate.bots_sin_arma_pct": {"d": -1, "max": 0},
    "coste.avisos_min": {"d": -1}, "coste.max_ms": {"d": -1, "max": 8}, "coste.max_ms_aparicion": {"d": -1, "max": 12},
    "natural.llegan": {"d": 1}, "natural.soldados_al_final": {"d": -1}, "natural.bloqueo_sin_combate_s": {"d": -1},
    "natural.bloqueo_sin_combate_max_s": {"d": -1, "max": 40}, "natural.bots_muertos": {"d": -1},
    "natural.bots_incapacitados": {"d": -1}, "natural.vida_bots_final": {"d": 1},
    "campana.llegan": {"d": 1}, "campana.caen_todos": {"d": 0}, "campana.bots_muertos": {"d": 0},
    "campana.bloqueo_sin_combate_max_s": {"d": -1, "max": 40}, "campana.empujones": {"d": -1}, "campana.botones": {"d": -1},
    "rush.rush_detectado": {"d": 1, "min": 1}, "rush.final_ataca_antes": {"d": 1, "min": 1},
    "rush.horda_comunes": {"d": 1}, "rush.final_aparece_a_u": {"d": 1}, "rush.puerta_a_tiro_pct": {"d": 1},
}

# Papeles de la escuadra, en el orden de los graficos (y de sus colores).
ROLES = ("asalto", "fusilero", "granadero", "francotirador")
VIDA_GRUPO = 400  # cuatro supervivientes de 100

PRUEBAS = {
    "puertas": "Puertas: romperlas o abrirlas para pasar",
    "escalada": "Escalada: trepar desniveles",
    "retirada": "Retirada: irse cuando el grupo los deja atrás",
    "combate": "Combate: daño y aguante de la escuadra",
    "parados": "Combate: soldados que se quedan parados",
    "coste": "Coste de los scripts",
    "rush": "Rush: el grupo pasa corriendo junto a la escuadra",
    "natural": "Partida natural: los bots recorren el capítulo",
    "campana": "Campaña: los bots juegan la campaña entera, mapa a mapa",
}

# Titulo, unidad del eje y que mide. bin = 1/0 por repeticion: se grafica el % de repeticiones con 1.
TEXTO = {
    "puertas.probadas": ("Puertas probadas", "puertas", "Puertas con un soldado a cada lado que debe pasar al otro."),
    "puertas.cruzadas_pct": ("Puertas que logran cruzar", "% de las probadas", "Pasan al otro lado en 20 s, rompiéndola o abriéndola."),
    "puertas.tiempo_cruce_s": ("Tiempo para cruzar una puerta", "segundos", "Mediana desde que aparece hasta que está al otro lado, golpes incluidos."),
    "puertas.tiempo_cruce_max_s": ("Peor tiempo para cruzar una puerta", "segundos", "La puerta que más tarda en cada mapa."),
    "puertas.golpes_por_rotura": ("Golpes para romper una puerta", "golpes", "Mediana de los golpes que necesita cada puerta rota."),
    "puertas.rotas": ("Puertas rotas a golpes", "puertas", "Por mapa."),
    "puertas.abiertas": ("Puertas abiertas sin romperlas", "puertas", "Por mapa."),
    "puertas.sin_intentar": ("Puertas que ni intentan", "puertas", "No la cruzan ni la golpean."),
    "puertas.a_la_vista": ("Puertas con un bot a la vista", "puertas", "El soldado ve a un superviviente y no golpea: no cuentan."),
    "puertas.atascados_al_aparecer": ("Soldados encajados al aparecer", "soldados", "No se mueven nada en 3 s: no cuentan como fallo de la puerta."),
    "puertas.protegidas_tocadas": ("Puertas protegidas tocadas", "puertas", "Con llave, con nombre o del refugio: deben quedar como estaban."),
    "escalada.subidas_probadas": ("Subidas probadas", "subidas", "Desniveles de 90 a 320 u entre zonas vecinas de la malla."),
    "escalada.trepan": ("Subidas en las que trepa", "subidas", "Usa la animación de trepar (no escaleras ni rampas)."),
    "escalada.llegan_pct": ("Llegan arriba", "% de las subidas", "Subidas trepadas (sin matarle) en las que llega arriba en 15 s."),
    "escalada.tiempo_subida_s": ("Tiempo de subida", "segundos", "Desde que aparece abajo hasta que está arriba."),
    "escalada.enganches_por_trepada": ("Enganches por subida", "enganches", "Veces que se queda enganchado al trepar, por subida."),
    "escalada.muertes_trepando": ("Muertos a media subida", "soldados", "Se mata al soldado en la mitad de las subidas."),
    "escalada.cadaveres_colgados": ("Cadáveres colgados", "cadáveres", "Muertos al trepar que quedan a más de 24 u del suelo."),
    "escalada.cadaveres_sin_comprobar": ("Cadáveres sin comprobar", "cadáveres", "No se pudo medir a qué altura quedaron."),
    "retirada.atras_fuera_s": ("Se van al quedarse atrás", "segundos", "Desde que el grupo se aleja fuera de su vista hasta que no queda ningún soldado."),
    "retirada.atras_especiales_s": ("Vuelven los especiales (quedan atrás)", "segundos", "Desde que el grupo se aleja hasta que el director vuelve a crear especiales."),
    "retirada.atras_van_al_refugio": ("Pasan a esperar en el refugio", "% de repeticiones", "Todos los que se van pasan a la emboscada del refugio.", "bin"),
    "retirada.refugio_fuera_s": ("Se van de la emboscada del refugio", "segundos", "Lo mismo, con los soldados ya en la emboscada del refugio."),
    "retirada.refugio_especiales_s": ("Vuelven los especiales (refugio)", "segundos", "Lo mismo, desde la emboscada del refugio."),
    "retirada.refugio_desaparecen": ("Los del refugio salen del mapa", "% de repeticiones", "Si los dejan atrás en el refugio, no vuelven.", "bin"),
    "retirada.borrado_antes_vuelve_cola": ("Borrado antes de atacar: vuelve a la cola", "% de repeticiones", "El motor borra a un soldado que aún espera: aparecerá después.", "bin"),
    "retirada.borrado_despues_se_retira": ("Borrado al atacar: pasa al refugio", "% de repeticiones", "El motor borra a un soldado ya en combate: espera en el refugio.", "bin"),
    "retirada.especiales_bloqueados": ("Sin especiales durante la emboscada", "% de repeticiones", "El director no crea especiales mientras quedan soldados.", "bin"),
    "retirada.sincontacto_retirada_s": ("Se retiran si no ven a nadie", "segundos", "Desde el ataque, sin ver a ningún superviviente."),
    "retirada.sincontacto_fuera_s": ("Se van si no ven a nadie", "segundos", "Desde el ataque hasta que no queda ningún soldado."),
    "combate.vida_grupo_pct_min": ("Vida que quita la escuadra", "% de la vida del grupo por minuto", f"Daño a los supervivientes por minuto, sobre {VIDA_GRUPO} de vida entre los cuatro."),
    "combate.dps_escuadra": ("Daño de la escuadra", "vida por segundo", "Daño a los supervivientes entre todos los soldados, por segundo."),
    "combate.asalto_absorbido_pct": ("Daño que para el asalto", "% del daño que le llega", "Su chaleco (de frente) y los topes por golpe."),
    "combate.asalto_fuego_x": ("Fuego que atrae el asalto", "veces el de los demás", "Daño que recibe por segundo frente a la media de los otros soldados."),
    "combate.bots_devueltos": ("Bots devueltos a la zona", "veces", "Validez de la prueba: un bot se aleja más de 800 u y se le devuelve."),
    "combate.bots_sin_arma_pct": ("Bots sin arma", "% del tiempo", "Validez de la prueba: debe ser 0."),
    "combate.duracion_s": ("Duración del combate", "segundos", "Hasta que caen todos los soldados o pasan 120 s."),
    "combate.primer_disparo_s": ("Primer disparo", "segundos", "Desde que empieza la prueba hasta que dispara el primer soldado."),
    "combate.soldados_muertos": ("Soldados que caen", "soldados (de 4)", "Muertos en los 120 s de combate."),
    "parados.vida_soldados_s": ("Tiempo de soldado en combate", "segundos", "Suma de lo que pasan vivos los soldados: la base de las tasas."),
    "parados.parados": ("Parados bajo fuego", "veces", "Pierde el 6 % de su vida en 3 s, se mueve menos de 40 u y no dispara."),
    "parados.parados_por10min": ("Parados bajo fuego", "veces cada 10 min de soldado", "Pierde el 6 % de su vida en 3 s, se mueve menos de 40 u y no dispara."),
    "parados.sin_disparar_pct": ("Sin disparar con un objetivo a tiro", "% del tiempo a tiro", "Ve a un superviviente a su alcance y lleva 3 s sin disparar (sin recargar ni curarse)."),
    "parados.puertas_en_combate": ("Puertas en combate", "veces", "Veces que un soldado se pone con una puerta durante el combate."),
    "parados.enganches": ("Enganches en combate", "veces", "Veces que un soldado se queda enganchado en el terreno."),
    "coste.avisos_min": ("Avisos de rendimiento con soldados", "avisos por minuto", "Repasos del script de más de ~1,5 ms, con la escuadra atacando."),
    "coste.avisos_min_base": ("Avisos de rendimiento sin soldados", "avisos por minuto", "Lo mismo antes de que aparezcan: lo que cuesta el resto."),
    "coste.max_ms": ("Repaso más lento en combate", "milisegundos", "El aviso más largo con la escuadra atacando."),
    "coste.max_ms_aparicion": ("Repaso más lento al aparecer", "milisegundos", "Desde el primer soldado hasta 6 s después."),
    "coste.max_ms_base": ("Repaso más lento sin soldados", "milisegundos", "El aviso más largo antes de que aparezcan."),
    "coste.p95_ms": ("Repaso lento típico en combate", "milisegundos", "Percentil 95 de los avisos con la escuadra atacando."),
    "natural.llegan": ("Llegan al refugio", "% de partidas", "Los bots terminan el capítulo en 18 min.", "bin"),
    "natural.minutos": ("Duración de la partida", "minutos", "Hasta llegar al refugio o pasar 18 min."),
    "natural.emboscadas": ("Emboscadas", "emboscadas", "Emboscadas de la escuadra en el capítulo."),
    "natural.soldados": ("Soldados que aparecen", "soldados", "En todo el capítulo."),
    "natural.soldados_muertos": ("Soldados muertos", "soldados", "Los matan los bots."),
    "natural.soldados_retirados": ("Soldados que se retiran", "soldados", "Se van del mapa o al refugio."),
    "natural.soldados_al_final": ("Soldados que quedan al final", "soldados", "Siguen en el mapa al terminar."),
    "natural.bots_muertos": ("Bots muertos", "bots", "Supervivientes muertos en la partida."),
    "natural.bots_incapacitados": ("Bots incapacitados", "veces", "Veces que cae un superviviente."),
    "natural.vida_bots_final": ("Vida de los bots al final", f"vida (de {VIDA_GRUPO})", "Suma de la vida de los cuatro al terminar."),
    "natural.empujones": ("Empujones de la prueba", "veces", "Los bots no avanzan en 25 s y la prueba los adelanta."),
    "natural.especiales_bloqueados_s": ("Sin especiales por una emboscada", "segundos", "Segundos con los especiales bloqueados por la escuadra."),
    "natural.bloqueo_sin_combate_s": ("Sin especiales ni combate", "segundos", "Especiales bloqueados sin que nadie combata."),
    "natural.bloqueo_sin_combate_max_s": ("Racha más larga sin especiales ni combate", "segundos", "La más larga de la partida."),
    "rush.rush_detectado": ("Detectan el rush", "% de repeticiones", "El mod se da cuenta de que el grupo pasa de largo.", "bin"),
    "rush.rush_s": ("Tiempo hasta detectar el rush", "segundos", "Desde que los bots echan a correr."),
    "rush.horda_comunes": ("Refuerzos tras el rush", "comunes", "Comunes nuevos en los 25 s siguientes."),
    "rush.final_aparece_a_u": ("Aparece la emboscada del refugio", "u del grupo a la puerta", "Distancia del grupo a la puerta del refugio cuando aparecen."),
    "rush.final_ataca_a_u": ("Ataca la emboscada del refugio", "u del grupo a la puerta", "Distancia del grupo a la puerta del refugio cuando atacan."),
    "rush.final_ataca_antes": ("La emboscada del refugio ataca antes de que entren", "% de repeticiones", "Atacan antes de que el grupo llegue a la puerta.", "bin"),
    "rush.final_soldados": ("Soldados en la emboscada del refugio", "soldados", "Los que atacan en el refugio."),
    "rush.puerta_a_tiro_pct": ("Soldados con la puerta a tiro", "% de los del refugio", "Sin pared entre el soldado y la puerta al atacar."),
    "rush.llegan_s": ("Tiempo de los bots hasta el refugio", "segundos", "Corriendo sin pararse a pelear."),
}
# Campana: lo mismo que natural, por mapa (una vez cada uno), y el combate de cada papel.
for _k in ("minutos", "emboscadas", "soldados", "soldados_muertos", "soldados_retirados", "soldados_al_final",
           "bots_muertos", "bots_incapacitados", "vida_bots_final", "empujones", "especiales_bloqueados_s",
           "bloqueo_sin_combate_s", "bloqueo_sin_combate_max_s"):
    TEXTO[f"campana.{_k}"] = TEXTO[f"natural.{_k}"]
TEXTO.update({
    "campana.llegan": ("Llegan al refugio (o ganan el final)", "% de mapas", "Los bots terminan el mapa en 20 min (el final, en 35).", "bin"),
    "campana.caen_todos": ("Caen los cuatro", "% de mapas", "La prueba lo apunta y pasa al mapa siguiente.", "bin"),
    "campana.dano_recibido_bots": ("Daño que reciben los bots", "puntos de vida", "De todo: soldados, infectados, fuego, caídas y fuego amigo."),
    "campana.dano_escuadron_pct": ("Daño del escuadrón", "% del daño que reciben los bots", "La parte que hacen los soldados."),
    "campana.bots_vivos": ("Bots vivos al terminar el mapa", "bots", "De cuatro."),
    "campana.empujones": ("Tramos guiados", "tramos", "Sin peligro, la prueba manda a los bots un 2-5 % más adelante (sin humanos no avanzan)."),
    "campana.guiados_pct": ("Tiempo guiados", "% del mapa", "Parte del tiempo con la orden de avanzar (sin ella, pelean, se curan o esperan)."),
    "campana.left4bots": ("Guía Left 4 Bots 2", "% de mapas", "Con su automatización activa, ella guía el mapa; la prueba solo saca a los bots del refugio.", "bin"),
    "campana.botones": ("Botones que pulsa la prueba", "veces", "Atascados junto a un evento, la prueba pulsa el botón por ellos."),
    "campana.nidos": ("Nidos que elige el francotirador", "veces", "En todo el mapa."),
    "campana.nido_altura_u": ("Altura del nido del francotirador", "u sobre su objetivo", "Mediana de los nidos del mapa."),
    "campana.franco_aparece_en_nido_pct": ("Francotirador que aparece en un nido", "% de apariciones", "Escondido y dominando el camino por delante del grupo: no tiene que ir a ningún sitio."),
    "campana.franco_nido_pct": ("Francotirador en un nido", "% de su tiempo vivo", "En el nido donde apareció o en uno al que ya llegó."),
    "campana.franco_no_lo_ve_pct": ("Francotirador sin nadie a la vista", "% de su tiempo vivo", "Motivo de no disparar «no lo ve» de la línea FSB FRANCO."),
    "campana.franco_vivo_s": ("Francotirador vivo", "s", "Suma de sus vidas en el mapa."),
    "campana.nido_rodeo_u": ("Rodeo a pie hasta el nido", "u", "Lo que tendrían que rodear los supervivientes andando, mediana del mapa."),
})
for _r in ROLES:
    TEXTO[f"campana.dano_{_r}"] = (f"Daño a los bots: {_r}", "vida", "Daño que hace este papel a los supervivientes en el mapa.")
    TEXTO[f"campana.disparos_{_r}"] = (f"Disparos: {_r}", "disparos", "En el mapa.")
    TEXTO[f"campana.impactos_pct_{_r}"] = (f"Impactos: {_r}", "% de los disparos", "Disparos que dan a un superviviente.")
    TEXTO[f"campana.punteria_pct_{_r}"] = (f"Puntería al disparar: {_r}", "% asentada", "Media de lo asentada que tiene la puntería al disparar (AimProgress).")
    TEXTO[f"campana.en_marcha_pct_{_r}"] = (f"Disparos en marcha: {_r}", "% de los disparos", "Disparos hechos mientras se mueve.")
TEXTO["campana.en_marcha_rifle_pct_francotirador"] = ("Disparos en marcha con el rifle: francotirador", "% de los disparos",
                                                       "Disparos del rifle de caza mientras se mueve (los de la magnum no cuentan).")
for _r in ROLES:
    TEXTO[f"combate.dps_{_r}"] = (f"Daño por segundo: {_r}", "vida por segundo", "Daño a los supervivientes por segundo que sigue vivo el soldado.")
    TEXTO[f"combate.reparto_dano_{_r}"] = (f"Parte del daño: {_r}", "% del daño de la escuadra", "Qué parte del daño a los supervivientes hace este soldado.")
    TEXTO[f"combate.reparto_fuego_{_r}"] = (f"Parte del fuego recibido: {_r}", "% del daño a la escuadra", "Qué parte del daño que reciben los soldados se lleva este.")


def texto(prueba, metrica):
    """(titulo, unidad, explicacion, binaria) de una metrica; las desconocidas, con su nombre."""
    t = TEXTO.get(f"{prueba}.{metrica}")
    if not t:
        return metrica.replace("_", " "), "", "", False
    return t[0], t[1], t[2], len(t) > 3 and t[3] == "bin"


def direccion(prueba, metrica):
    return META.get(f"{prueba}.{metrica}", {}).get("d", 0)


def criterio(prueba, metrica):
    """Texto del criterio, como en el resumen ("<= 6", ">= 1", "mediana <= 1", "34-40"), o ""."""
    m = META.get(f"{prueba}.{metrica}")
    if not m:
        return ""
    if "max" in m:
        return f"<= {m['max']}"
    if "min" in m:
        return f">= {m['min']}"
    if "med" in m:
        return f"mediana <= {m['med']}"
    if "lo" in m:
        return f"{m['lo']}-{m['hi']}"
    return ""
