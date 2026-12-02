# ==============================================================================
# DATOS EN TIEMPO REAL DE LA ESTACIÓN 87585 (OGIMET) Y COMPARACIÓN CON EL SMN
# ==============================================================================
# Para usar los modelos con datos actuales hace falta la TMAX y la TMIN de la
# estación 87585 (Buenos Aires Observatorio) hasta ayer. El SMN las publica,
# pero su sitio de descargas no admite pedidos automáticos. Ogimet
# (www.ogimet.com) replica los mensajes SYNOP que la estación manda cada hora
# a la red de la OMM, así que son mediciones de la misma estación.
#
# Este script:
#   1. Baja los SYNOP de la estación mes por mes (con caché en data/ogimet/).
#   2. Los decodifica: temperatura de cada hora (grupo 1snTTT de la sección 1)
#      y máxima y mínima informadas (grupos 1snTxTxTx y 2snTnTnTn de la
#      sección 333).
#   3. Arma la máxima y la mínima de cada día de tres formas y las compara con
#      el SMN (smn_datos_meteorologicos_desde_2021.lst) en el período en que
#      se superponen, para ver cuál reproduce el dato oficial.
#
# El "día" del SMN es el día UTC: de las 21 h local del día anterior a las
# 21 h local (se probaron las 24 ventanas posibles con las temperaturas
# horarias y esa es la que más coincide). Formas de calcular el dato del día D:
#   horaria     máximo / mínimo de las temperaturas horarias del día UTC D.
#               No ve el pico entre una hora y otra.
#   synop_00    máxima informada a las 00 UTC del día D+1 (cubre de 12 a 24 UTC).
#   synop_12    máxima informada a las 12 UTC del día D+1 y mínima informada a
#               las 12 UTC del día D (cubre de 00 a 12 UTC).
#   combinada   la mayor entre synop_00 y horaria (máxima) y la menor entre
#               synop_12 y horaria (mínima): cada informe cubre solo 12 horas,
#               y las horarias completan el resto del día. Es la que se usa.
#
# Ogimet pide no abusar: se baja un mes por pedido, con pausa entre pedidos,
# y lo bajado queda guardado.
#   Rscript R/11_ogimet.R                       compara ago-2025 a jul-2026
#   OGIMET_DESDE=2026-11-01 Rscript R/11_ogimet.R  baja también lo reciente
# ==============================================================================

library(tidyverse)
library(lubridate)

estacion  <- "87585"
dir_cache <- "data/ogimet"
dir.create(dir_cache, recursive = TRUE, showWarnings = FALSE)
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
dir.create("results/figures", recursive = TRUE, showWarnings = FALSE)

desde <- as.Date(Sys.getenv("OGIMET_DESDE", "2025-08-01"))
hasta <- as.Date(Sys.getenv("OGIMET_HASTA", "2026-07-31"))

# ------------------------------------------------------------------------------
# 1. Descarga mes por mes
# ------------------------------------------------------------------------------
# Cada mes se pide desde el último día del mes anterior hasta el primero del
# siguiente, para tener las horas UTC que caen en otro día local.
bajar_mes <- function(inicio_mes) {
  archivo <- file.path(dir_cache, paste0("synop_", estacion, "_", format(inicio_mes, "%Y_%m"), ".txt"))
  fin_mes <- ceiling_date(inicio_mes, "month") - 1
  mes_completo <- fin_mes + 2 < Sys.Date()
  # Los meses terminados se bajan una sola vez; el mes en curso, siempre
  if (file.exists(archivo) && mes_completo) return(archivo)
  url <- paste0("https://www.ogimet.com/cgi-bin/getsynop?block=", estacion,
                "&begin=", format(inicio_mes - 1, "%Y%m%d"), "0000",
                "&end=", format(fin_mes + 1, "%Y%m%d"), "2300")
  message("Bajando ", format(inicio_mes, "%Y-%m"), " de Ogimet...")
  lineas <- tryCatch(readLines(url, warn = FALSE), error = function(e) {
    message("AVISO: falló la descarga de ", format(inicio_mes, "%Y-%m"), ": ", conditionMessage(e))
    character(0)
  })
  lineas <- lineas[startsWith(lineas, paste0(estacion, ","))]
  if (length(lineas) == 0) {
    message("AVISO: Ogimet no devolvió mensajes para ", format(inicio_mes, "%Y-%m"))
    return(NULL)
  }
  writeLines(lineas, archivo)
  Sys.sleep(20)   # pausa entre pedidos
  archivo
}

meses    <- seq(floor_date(desde, "month"), floor_date(hasta, "month"), by = "month")
archivos <- compact(map(meses, bajar_mes))

# ------------------------------------------------------------------------------
# 2. Decodificación de los SYNOP
# ------------------------------------------------------------------------------
# Grupo snTTT: s = 0 positivo, 1 negativo; TTT en décimas de grado
temp_grupo <- function(g) {
  if (is.na(g) || grepl("/", g)) return(NA_real_)
  signo <- if (substr(g, 2, 2) == "1") -1 else 1
  signo * as.numeric(substr(g, 3, 5)) / 10
}

# Primer grupo de una sección que empieza con 'cifra', si aparece antes que
# los grupos de cifras mayores (los grupos van en orden creciente)
buscar_grupo <- function(grupos, cifra) {
  for (g in grupos) {
    inicial <- substr(g, 1, 1)
    if (inicial == cifra) return(g)
    if (grepl("^[0-9]$", inicial) && inicial > cifra) return(NA_character_)
  }
  NA_character_
}

decodificar <- function(mensaje) {
  grupos <- strsplit(sub("=+$", "", trimws(mensaje)), "\\s+")[[1]]
  i_est  <- match(estacion, grupos)
  if (is.na(i_est)) return(tibble(temp = NA_real_, tmax_inf = NA_real_, tmin_inf = NA_real_))
  i_333  <- match("333", grupos)
  fin_s1 <- if (is.na(i_333)) length(grupos) else i_333 - 1
  # Sección 1: después de iRiXhVV y Nddff (y de 00fff si el viento es >= 99)
  s1 <- grupos[seq(i_est + 1, fin_s1)]
  s1 <- s1[-(1:2)]
  if (length(s1) > 0 && startsWith(s1[1], "00")) s1 <- s1[-1]
  s3 <- if (is.na(i_333)) character(0) else grupos[seq(i_333 + 1, length(grupos))]
  # En la sección 333, cortar antes de las secciones regionales (555, etc.)
  corte <- match(c("444", "555"), s3)
  if (any(!is.na(corte))) s3 <- s3[seq_len(min(corte, na.rm = TRUE) - 1)]
  tibble(
    temp     = temp_grupo(buscar_grupo(s1, "1")),
    tmax_inf = temp_grupo(buscar_grupo(s3, "1")),
    tmin_inf = temp_grupo(buscar_grupo(s3, "2"))
  )
}

synop <- map_dfr(archivos, ~ read_csv(.x, col_names = FALSE, col_types = cols(.default = "c"))) %>%
  transmute(hora_utc = make_datetime(as.integer(X2), as.integer(X3), as.integer(X4),
                                     as.integer(X5), as.integer(X6), tz = "UTC"),
            mensaje = X7) %>%
  distinct(hora_utc, .keep_all = TRUE) %>%
  arrange(hora_utc)

synop <- bind_cols(synop, map_dfr(synop$mensaje, decodificar)) %>%
  mutate(hora_local = with_tz(hora_utc, "America/Argentina/Buenos_Aires"),
         fecha_utc = as.Date(hora_utc),
         hora = hour(hora_utc))

cat("\nMensajes decodificados:", nrow(synop), "| con temperatura:", sum(!is.na(synop$temp)),
    "| con máxima informada:", sum(!is.na(synop$tmax_inf)),
    "| con mínima informada:", sum(!is.na(synop$tmin_inf)), "\n")
cat("Horas UTC con máxima informada:\n")
print(table(synop$hora[!is.na(synop$tmax_inf)]))
cat("Horas UTC con mínima informada:\n")
print(table(synop$hora[!is.na(synop$tmin_inf)]))

# ------------------------------------------------------------------------------
# 3. Dato diario de tres formas
# ------------------------------------------------------------------------------
horaria <- synop %>%
  filter(!is.na(temp)) %>%
  group_by(Date = fecha_utc) %>%
  summarise(n_horas = n(), TMAX_horaria = max(temp), TMIN_horaria = min(temp), .groups = "drop")

# Fecha a la que se asigna cada informe: el día anterior para las máximas
# (00 y 12 UTC del día siguiente) y el mismo día para la mínima de 12 UTC
informado <- synop %>%
  summarise(
    .by = fecha_utc,
    tmax_00 = first(tmax_inf[hora == 0], default = NA),
    tmax_12 = first(tmax_inf[hora == 12], default = NA),
    tmin_12 = first(tmin_inf[hora == 12], default = NA)
  )

diario <- horaria %>%
  left_join(informado %>% transmute(Date = fecha_utc - 1, TMAX_synop_00 = tmax_00,
                                    TMAX_synop_12 = tmax_12), by = "Date") %>%
  left_join(informado %>% transmute(Date = fecha_utc, TMIN_synop_12 = tmin_12), by = "Date") %>%
  # Días con pocas horas: la horaria no es confiable
  mutate(TMAX_horaria = if_else(n_horas >= 18, TMAX_horaria, NA_real_),
         TMIN_horaria = if_else(n_horas >= 18, TMIN_horaria, NA_real_),
         TMAX_combinada = pmax(TMAX_synop_00, TMAX_horaria, na.rm = TRUE),
         TMIN_combinada = pmin(TMIN_synop_12, TMIN_horaria, na.rm = TRUE))

write_csv(diario %>% select(Date, n_horas, TMAX = TMAX_combinada, TMIN = TMIN_combinada),
          file.path(dir_cache, paste0("diario_", estacion, ".csv")))

diario <- diario %>% filter(Date >= desde, Date <= hasta)

# ------------------------------------------------------------------------------
# 4. Comparación con el SMN
# ------------------------------------------------------------------------------
smn <- read.delim("data/smn/smn_datos_meteorologicos_desde_2021.lst") %>%
  filter(trimws(NRO_OMM) == estacion) %>%
  transmute(Date = as.Date(trimws(FECHA), format = "%d/%m/%Y"),
            TMAX_smn = suppressWarnings(as.numeric(trimws(TMAX))),
            TMIN_smn = suppressWarnings(as.numeric(trimws(TMIN))))

comparar <- function(df, var_smn, var_og, etiqueta) {
  d <- df %>% filter(!is.na(.data[[var_smn]]), !is.na(.data[[var_og]]))
  dif <- d[[var_og]] - d[[var_smn]]
  tibble(Variable = sub("_smn", "", var_smn), Forma = etiqueta,
         Dias = nrow(d), Dias_SMN = sum(!is.na(df[[var_smn]])),
         Sesgo = mean(dif), DE_dif = sd(dif), MAE = mean(abs(dif)),
         Pct_exacto = 100 * mean(abs(dif) < 0.05),
         Pct_hasta_0_5 = 100 * mean(abs(dif) <= 0.5),
         Correlacion = cor(d[[var_og]], d[[var_smn]]))
}

junto <- smn %>% filter(Date >= desde, Date <= hasta) %>% left_join(diario, by = "Date")

comparacion <- bind_rows(
  comparar(junto, "TMAX_smn", "TMAX_horaria", "horaria"),
  comparar(junto, "TMAX_smn", "TMAX_synop_00", "synop_00"),
  comparar(junto, "TMAX_smn", "TMAX_synop_12", "synop_12"),
  comparar(junto, "TMIN_smn", "TMIN_horaria", "horaria"),
  comparar(junto, "TMAX_smn", "TMAX_combinada", "combinada"),
  comparar(junto, "TMIN_smn", "TMIN_synop_12", "synop_12"),
  comparar(junto, "TMIN_smn", "TMIN_combinada", "combinada")
)

cat("\n=== OGIMET CONTRA SMN, ", format(desde), " a ", format(hasta), " (°C) ===\n", sep = "")
print(comparacion %>% mutate(across(where(is.double), ~ round(.x, 2))), width = Inf)
write_csv(comparacion, "results/tables/ogimet_vs_smn.csv")
write_csv(junto, "results/tables/ogimet_vs_smn_por_dia.csv")
