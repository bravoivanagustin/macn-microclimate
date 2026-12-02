# Input data

The datalogger and insect trap data belong to the Museo Argentino de Ciencias Naturales (MACN) and are not included in this repository. The scripts expect this layout (paths relative to the repository root):

```
data/
├── hobo/                 HOBO exports, one .txt per datalogger and measurement period
├── smn/
│   ├── smn_datos_meteorologicos_1991_2020.xlsx
│   └── smn_datos_meteorologicos_desde_2021.lst
├── trampas/
│   ├── coleopteros/<room>_coleopteros.csv
│   └── lepidopteros/<room>_lepidopteros.csv
├── procesados/           caches written by the scripts (station 87585 only)
└── ogimet/               SYNOP cache written by R/11_ogimet.R
```

## `hobo/`

Cleaned HOBOware text exports, named `<SITE>-<start dd_mm_yyyy>-<end dd_mm_yyyy>[-<location>].txt` (for example `MACN_Pv-03_01_2019-05_01_2020-Anexo.txt`). They are `;`-separated, with decimal commas and a UTF-8 BOM:

```
"Date";"Time, GMT-03:00";"Temp, °C";"RH, %";"DewPt, °C"
25/03/22;20:00:00;22,681;66,100;16,048
```

Dates are `dd/mm/yy`. The sampling interval varies between files (15 min to 4 h). The first and last day of each file are incomplete and are dropped by the scripts. The site, sub-location and datalogger of each series are derived from the file name (see `extraer_info_sala()` in `R/01_modelo_rezagos.R`).

## `smn/`

Daily data from the [Servicio Meteorológico Nacional](https://www.smn.gob.ar/descarga-de-datos) for all stations; the scripts keep station 87585 (Buenos Aires Observatorio).

- `smn_datos_meteorologicos_1991_2020.xlsx`: 1991–2020, numeric `NRO_OMM`, variables as text with `"S/D"` for missing values.
- `smn_datos_meteorologicos_desde_2021.lst`: 2021 onwards, tab-separated with space-padded fields.

## `trampas/`

One CSV per room and taxon (coleopterans and lepidopterans), one row per trap check, with the number of insects caught since the previous check:

```
fecha,cantidad
2019-11-25,2
2019-12-11,2
```
