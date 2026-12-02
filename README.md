# macn-microclimate

[![CI](https://github.com/bravoivanagustin/macn-microclimate/actions/workflows/ci.yml/badge.svg)](https://github.com/bravoivanagustin/macn-microclimate/actions/workflows/ci.yml) ![R](https://img.shields.io/badge/R-4.5-276DC3) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

How fast, and how much, does outdoor weather reach the collection rooms of a natural history museum? This project models the daily indoor temperature of 14 HOBO datalogger series in storage rooms of the Museo Argentino de Ciencias Naturales (MACN) and two associated collections (2014–2025) as a function of outdoor temperature at Buenos Aires Observatory (SMN station 87585). It uses distributed-lag regression with AR(1) errors fitted by generalized least squares, validates the models as one-day-ahead forecasts with a rolling origin, and relates insect trap captures to outdoor temperature.

## Features

- **Distributed-lag models**: indoor daily max (and min) temperature regressed on outdoor temperature of the same day and up to 14 previous days, plus an annual sine/cosine cycle (`nlme::gls`, ML).
- **Autocorrelated errors**: AR(1) errors on a calendar-day index, so gaps between measurement periods are respected; AR(2) and ARMA(1,1) as robustness checks.
- **Lag window selection** by AIC, and the **cumulative effect** (sum of lag coefficients) with its standard error from the full covariance matrix.
- **Comparison with the usual 3-day moving average**, as a nested model (likelihood-ratio test).
- **Out-of-sample forecasting** with a rolling origin and expanding window: the lag window is fixed on the first training half, then the model is refitted every 30 days. "Explanatory" (uses today's outdoor temperature) vs "predictive" (only yesterday and before) models, plus a GLS best-linear-unbiased-prediction correction using the last measured indoor value.
- **Daily min–max band** combining both forecasts, with calibrated coverage.
- **Residual diagnostics**: ACF on a daily grid, normality and constant variance, day-of-week effects.
- **Insect captures**: Poisson, quasi-Poisson and negative binomial models with an exposure offset.
- **Real-time outdoor data** from Ogimet SYNOP reports, compared against the official SMN daily series.

## Results

Cumulative effect of outdoor maximum temperature on indoor maximum temperature (°C indoor per °C outdoor, sustained), lag window chosen by AIC:

| Series | Days | Lags | Effect (SE) |
|---|---:|---|---|
| BA-v | 1269 | 0–7 | 0.63 (0.02) |
| MACN-Ar | 78 | 0–2 | 0.60 (0.10) |
| MACN-Pv Anexo | 366 | 0–2 | 0.55 (0.02) |
| MACN-Pv Ameghino | 269 | 0–13 | 0.50 (0.04) |
| MACN-Ict Laboratorio | 398 | 0–11 | 0.50 (0.04) |
| MACN-Ma | 332 | 0–10 | 0.47 (0.04) |
| MACN-Or Antigua | 693 | 0–14 | 0.44 (0.03) |
| MACN-Ict Colección | 710 | 0–10 | 0.39 (0.03) |
| MACN-Or Azara | 357 | 0–10 | 0.36 (0.03) |
| MACN-In Arriba | 52 | 0–5 | 0.28 (0.05) |
| MACN-Pv General | 303 | 0–5 | 0.27 (0.03) |
| MACN-He | 194 | 0–9 | 0.27 (0.03) |
| BA-Pb | 325 | 0–7 | 0.25 (0.03) |
| MACN-In Abajo | 52 | 0–4 | 0.22 (0.04) |

- Outdoor temperature carries information about indoor temperature in every series, after removing the annual cycle. Rooms differ mainly in **how fast** the effect arrives, not in whether it arrives.
- The 3-day moving average works for exposed rooms but strongly underestimates insulated ones (about 4× for MACN-Pv Ameghino).
- Using only past outdoor data, the predictive model forecasts indoor maximum temperature with an RMSE of 0.5–1.6 °C; correcting with the last measured indoor value brings it below 0.5 °C in most rooms.
- AR(1) errors lower the AIC by 23–1468 points relative to independent errors; ignoring the autocorrelation would understate the standard error of the cumulative effect by a factor of 1.1–2.
- Insect capture rates increase about 23 % per °C of mean outdoor temperature; outdoor relative humidity adds no information.

Because each room was measured in a different period, comparisons between rooms are descriptive.

## Installation

Developed with R 4.5.2. Requires the packages `tidyverse`, `lubridate`, `readxl`, `nlme`, `MASS` and `patchwork`.

```bash
git clone https://github.com/bravoivanagustin/macn-microclimate && cd macn-microclimate
Rscript -e 'install.packages(c("tidyverse", "lubridate", "readxl", "nlme", "MASS", "patchwork"))'
```

## Data

The datalogger and insect trap data belong to the MACN and are **not redistributed**. See [`data/README.md`](data/README.md) for the expected files and layout. Outdoor data come from the [Servicio Meteorológico Nacional](https://www.smn.gob.ar/descarga-de-datos) (daily series, station 87585) and from [Ogimet](https://www.ogimet.com/) (SYNOP reports, downloaded by `R/11_ogimet.R`).

`results/` contains the figures and aggregated tables produced from the full data; day-by-day tables with indoor measurements are not included.

## Usage

Run the scripts from the repository root, in order:

```bash
Rscript R/01_modelo_rezagos.R            # distributed-lag model, indoor max
Rscript R/02_modelo_rezagos_min.R        # same for indoor min (and SMN caches)
Rscript R/03_analisis_trampas.R          # insect captures
VARIABLE=max Rscript R/04_modelo_pronostico.R   # rolling-origin forecasts
VARIABLE=min Rscript R/04_modelo_pronostico.R
Rscript R/05_diagnostico_residuos.R      # residual ACF, AR(2)/ARMA(1,1)
Rscript R/06_dia_semana.R                # day-of-week effect
SERIE="MACN_Pv - Ameghino" INFORME=1 Rscript R/07_residuos_tiempo.R   # residuals with and without AR(1)
Rscript R/08_supuestos.R                 # normality and variance
Rscript R/09_exploratorio.R              # descriptive tables and timeline
Rscript R/10_banda_min_max.R             # daily min–max band
Rscript R/11_ogimet.R                    # Ogimet vs SMN
Rscript R/12_esquema_origen_movil.R      # rolling-origin diagram (no data needed)
```

Each script writes to `results/tables/` and `results/figures/`. The first run of `01`/`02` reads the 72 MB SMN spreadsheet and caches station 87585 in `data/procesados/`. Code comments are in Spanish.

## Project layout

```
R/          analysis scripts, numbered in run order
data/       input data (not included; see data/README.md)
results/    figures and aggregated tables
```

## Lint

```bash
Rscript -e 'lintr::lint_dir("R")'
```

## Authors

Iván Agustín Bravo, Agustín Calo, Matías Cogno and Delfina Kiss.

## References

- Akaike, H. (1974). A new look at the statistical model identification. *IEEE Transactions on Automatic Control*, 19(6), 716–723.
- Goldberger, A. S. (1962). Best linear unbiased prediction in the generalized linear regression model. *Journal of the American Statistical Association*, 57(298), 369–375.
- Hyndman, R. J., & Athanasopoulos, G. (2021). *Forecasting: Principles and Practice* (3rd ed.). OTexts. https://otexts.com/fpp3/
- Pinheiro, J. C., & Bates, D. M. (2000). *Mixed-Effects Models in S and S-PLUS*. Springer.
- Schwartz, J. (2000). The distributed lag between air pollution and daily deaths. *Epidemiology*, 11(3), 320–326.
- Tashman, L. J. (2000). Out-of-sample tests of forecasting accuracy: an analysis and review. *International Journal of Forecasting*, 16(4), 437–450.
- Thomson, G. (1986). *The Museum Environment* (2nd ed.). Butterworth-Heinemann.
- Venables, W. N., & Ripley, B. D. (2002). *Modern Applied Statistics with S* (4th ed.). Springer.

## License

Code is released under the [MIT License](LICENSE). The underlying datalogger and trap data remain property of the MACN.
