# Données de la carte (docs/donnees/), lues par la page web de GitHub Pages et par l'appli Shiny. Lancé par chaine/lancer.py après e5_export.py.
import gzip
import json
import re
import shutil
import struct
from pathlib import Path

import geopandas as gpd
import numpy as np
import shapely

RACINE = Path(__file__).resolve().parent.parent
SOURCE = RACINE / "donnees" / "carte_interactive"
SORTIE = RACINE / "docs" / "donnees"
ECHELLES = {"dep": "data_departements.js", "epci": "data_epci.js", "com": "data_communes.js"}


def lire(fichier):
    # fichiers écrits pour l'ancienne carte : du GeoJSON précédé de « window.X = »
    texte = (SOURCE / fichier).read_text(encoding="utf-8")
    texte = re.sub(r"^window\.[A-Z_]+ = ", "", texte).rstrip().rstrip(";")
    g = gpd.GeoDataFrame.from_features(json.loads(texte)["features"], crs=4326)
    # une commune arrive en collection de géométries : seuls ses polygones sont gardés
    g["geometry"] = [shapely.unary_union([p for p in x.geoms if p.geom_type in ("Polygon", "MultiPolygon")]) if x.geom_type == "GeometryCollection" else x for x in g.geometry]
    return g


def ecrire(g, nom):
    # extension .json plutôt que .geojson : GitHub Pages compresse le JSON à l'envoi
    # contours seuls, au dix-millième de degré (une dizaine de mètres) ; la page les numérote dans l'ordre du fichier
    formes = gpd.GeoDataFrame(geometry=shapely.set_precision(g.geometry.values, 0.0001), crs=4326)
    f = SORTIE / f"{nom}.json"
    f.write_text(formes.to_json(drop_id=True, separators=(",", ":")), encoding="utf-8")
    # valeurs en colonnes, dans le même ordre, à deux décimales
    d = g.drop(columns="geometry")
    nombres = d.select_dtypes("number").columns
    d[nombres] = d[nombres].round(2)
    colonnes = {c: [None if v != v else v for v in d[c].tolist()] for c in d.columns}
    v = SORTIE / f"{nom}_valeurs.json"
    v.write_text(json.dumps(colonnes, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"  {nom} : {len(g)} territoires, contours {f.stat().st_size / 1e6:.1f} Mo, valeurs {v.stat().st_size / 1e6:.1f} Mo")


def voisins(n_com):
    # zone de chaque commune, réécrite en tableaux compacts : départs triés, arrivées sur 2 octets, poids en centièmes sur 1 octet
    b = (SOURCE / "voisins.bin").read_bytes()
    n = struct.unpack("<i", b[:4])[0]
    i = np.frombuffer(b, "<i4", n, 4)
    j = np.frombuffer(b, "<i4", n, 4 + 4 * n)
    w = np.frombuffer(b, "u1", n, 4 + 8 * n)
    if i.max() >= n_com or j.max() >= 65536:
        raise RuntimeError("voisins.bin ne correspond pas aux communes de data_communes.js")
    ordre = np.argsort(i, kind="stable")
    debuts = np.searchsorted(i[ordre], np.arange(n_com + 1)).astype("<u4")
    # compressé ici (date fixée pour un fichier identique à chaque passage) : GitHub Pages ne compresse pas ces octets, la page le décompresse
    f = SORTIE / "voisins.bin.gz"
    f.write_bytes(gzip.compress(struct.pack("<I", n_com) + debuts.tobytes() + j[ordre].astype("<u2").tobytes() + w[ordre].tobytes(), 9, mtime=0))
    print(f"  {f.name} : {n} liens, {f.stat().st_size / 1e6:.1f} Mo")


def main():
    SORTIE.mkdir(parents=True, exist_ok=True)
    n_com = 0
    for nom, fichier in ECHELLES.items():
        g = lire(fichier)
        ecrire(g, nom)
        if nom == "com":
            n_com = len(g)
    voisins(n_com)
    shutil.copy(SOURCE / "editions.json", SORTIE / "editions.json")
    print("Données écrites dans docs/donnees/. Test de la page en local : python -m http.server -d docs, puis http://localhost:8000")


if __name__ == "__main__":
    main()
