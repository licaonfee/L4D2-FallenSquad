# Registro de pruebas por versión

Una carpeta por versión del addon (`0.5/`, `0.6/`...) con:

- las ejecuciones de la batería de pruebas que guarda `py tareas.py bateria --registrar`: `bateria_<fecha>_datos.csv`, `_resumen.csv` e `_info.json`;
- las mediciones de daño que guarda `py tareas.py medir --registrar`: `medir_<fecha>_<modo>.csv` e `_info.json`.

- Cómo se registran y el formato de cada archivo: [docs/pruebas.md](../docs/pruebas.md#registrar-los-resultados-de-una-versión).
- Gráficos y tabla comparativa entre versiones: `py tareas.py graficos` (en `resultados/graficos/`).

Los archivos de una versión no se editan: si una medición sale mal, se borran sus archivos y se repite.
