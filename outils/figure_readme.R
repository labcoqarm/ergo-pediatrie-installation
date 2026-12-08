# Carte du score départemental pour le README (figures/score_departements.png), à partir des fichiers de l'appli. Lancer depuis la racine du projet.

library(ggplot2)
library(patchwork)
source("R/donnees.R")

# Mêmes six couleurs et mêmes classes de même effectif que l'application (app.R)
PALETTE <- c("#FFFFCC", "#C7E9B4", "#7FCDBB", "#41B6C4", "#2C7FB8", "#253494")
IDF <- c("75", "77", "78", "91", "92", "93", "94", "95")
# textes posés sur la carte (échelle, nord, numéros de l'encadré) en Arial, comme les titres
update_geom_defaults("text", list(family = "Arial"))

dep <- lire_couche("resultats/carte_interactive/data_departements.js")
bornes <- unique(quantile(dep$score, seq(0, 1, length.out = 7), names = FALSE, type = 1))
etiquettes <- paste(format(round(head(bornes, -1)), trim = TRUE), "à", format(round(bornes[-1]), trim = TRUE))
dep$classe <- cut(dep$score, bornes, labels = etiquettes, include.lowest = TRUE)

# Flèche du nord fine et échelle en simple trait, en gris (carte en longitude/latitude)
echelle_nord <- function(emprise, km) {
  larg <- emprise[["xmax"]] - emprise[["xmin"]]
  haut <- emprise[["ymax"]] - emprise[["ymin"]]
  dx <- km / (111.32 * cos(mean(c(emprise[["ymin"]], emprise[["ymax"]])) * pi / 180)) # km convertis en degrés de longitude
  x0 <- emprise[["xmin"]] + larg * 0.03
  y0 <- emprise[["ymin"]] + haut * 0.03
  xn <- emprise[["xmax"]] - larg * 0.04
  yn <- emprise[["ymax"]] - haut * 0.1
  list(
    annotate("segment", x = x0, xend = x0 + dx, y = y0, yend = y0, colour = "grey35", linewidth = 0.4),
    annotate("segment", x = c(x0, x0 + dx), xend = c(x0, x0 + dx), y = y0, yend = y0 + haut * 0.012, colour = "grey35", linewidth = 0.4),
    annotate("text", x = x0 + dx / 2, y = y0 + haut * 0.03, label = paste(km, "km"), size = 3, colour = "grey35"),
    annotate("segment", x = xn, xend = xn, y = yn, yend = yn + haut * 0.06, colour = "grey35", linewidth = 0.4, arrow = arrow(length = unit(1.8, "mm"), type = "closed")),
    annotate("text", x = xn, y = yn + haut * 0.085, label = "N", size = 3.2, colour = "grey35")
  )
}

# Titre qui donne le résultat, sous-titre avec les trois premiers départements hors Île-de-France
classement <- dep[order(-dep$score), ]
hors_idf <- head(classement$nom[!classement$dep %in% IDF], 3)
titre <- "Les départements les plus favorables à un cabinet entourent Paris"
sous_titre <- sprintf("Ergothérapie pédiatrique libérale. Hors Île-de-France, les mieux placés sont : %s, %s, %s", hors_idf[1], hors_idf[2], hors_idf[3])

carte <- ggplot(dep) +
  geom_sf(aes(fill = classe), colour = "white", linewidth = 0.2) +
  scale_fill_manual(values = PALETTE, name = "Score d'opportunité (0 à 100), six classes de même effectif", drop = FALSE) +
  guides(fill = guide_legend(nrow = 1, title.position = "top", label.position = "bottom", keywidth = unit(13, "mm"), keyheight = unit(3, "mm"))) +
  echelle_nord(sf::st_bbox(dep), 200) +
  labs(
    title = titre,
    subtitle = sous_titre,
    caption = paste0("Encadré : Paris et la petite couronne. Sources : RPPS, DREES, Insee, FINESS, IGN Admin Express. Calcul du ", jsonlite::fromJSON("resultats/carte_interactive/editions.json")$calcul, ".")
  ) +
  theme_void(base_family = "Arial") +
  theme(
    plot.title = element_text(face = "bold", size = 13, margin = margin(b = 4)),
    plot.subtitle = element_text(colour = "grey35", size = 10, margin = margin(b = 8)),
    plot.caption = element_text(colour = "grey45", size = 8, hjust = 0),
    plot.title.position = "plot",
    plot.caption.position = "plot",
    legend.position = "bottom",
    legend.justification = "left",
    legend.title = element_text(size = 9, colour = "grey25"),
    legend.text = element_text(size = 8, colour = "grey25"),
    plot.margin = margin(10, 10, 8, 10)
  )

# Encadré : les départements d'Île-de-France sont trop petits pour être lus sur la carte entière
petite_couronne <- dep[dep$dep %in% c("75", "92", "93", "94"), ]
encadre <- ggplot(dep[dep$dep %in% IDF, ]) +
  geom_sf(aes(fill = classe), colour = "white", linewidth = 0.3, show.legend = FALSE) +
  geom_sf_text(data = petite_couronne, aes(label = dep), size = 2.6, colour = "white", fontface = "bold") +
  scale_fill_manual(values = PALETTE, drop = FALSE) +
  coord_sf(xlim = sf::st_bbox(petite_couronne)[c(1, 3)] + c(-0.12, 0.12), ylim = sf::st_bbox(petite_couronne)[c(2, 4)] + c(-0.08, 0.08), expand = FALSE) +
  theme_void() +
  theme(panel.border = element_rect(colour = "grey60", fill = NA, linewidth = 0.4), plot.background = element_rect(fill = "white", colour = NA))

# Encadré posé dans l'Atlantique, sous la Bretagne
carte + inset_element(encadre, left = 0, bottom = 0.2, right = 0.2, top = 0.42)
ggsave("figures/score_departements.png", width = 8, height = 8.4, dpi = 200, bg = "white")
