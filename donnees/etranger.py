"""Championnats étrangers ajoutés à la pyramide : Allemagne et Espagne (deux divisions pros
jouables), et les clubs d'autres pays qui reviennent souvent en coupe d'Europe.
On garde la VILLE ; le reste du nom est inventé (droits sur les noms des clubs).
Coordonnées approximatives (latitude, longitude) pour les distances.
"""
import zlib

ALLEMAGNE_D1 = [("Kiel", 54.32, 10.13), ("Flensburg", 54.79, 9.44), ("Berlin", 52.52, 13.40),
    ("Magdeburg", 52.13, 11.63), ("Mannheim", 49.49, 8.47), ("Melsungen", 51.13, 9.55),
    ("Hannover", 52.37, 9.73), ("Hamburg", 53.55, 9.99), ("Gummersbach", 51.03, 7.56),
    ("Leipzig", 51.34, 12.37), ("Göppingen", 48.70, 9.65), ("Erlangen", 49.59, 11.00),
    ("Lemgo", 52.03, 8.90), ("Eisenach", 50.97, 10.32), ("Wetzlar", 50.56, 8.50),
    ("Wuppertal", 51.26, 7.15), ("Stuttgart", 48.78, 9.18), ("Minden", 52.29, 8.92)]
ALLEMAGNE_D2 = [("Balingen", 48.27, 8.85), ("Potsdam", 52.39, 13.06), ("Lübbecke", 52.31, 8.62),
    ("Dormagen", 51.09, 6.84), ("Hagen", 51.37, 7.47), ("Coburg", 50.26, 10.96), ("Essen", 51.46, 7.01),
    ("Bietigheim", 48.96, 9.13), ("Großwallstadt", 49.88, 9.15), ("Konstanz", 47.66, 9.18),
    ("Emsdetten", 52.17, 7.53), ("Ludwigshafen", 49.48, 8.44), ("Hamm", 51.68, 7.82),
    ("Rostock", 54.09, 12.10), ("Dessau", 51.84, 12.24), ("Krefeld", 51.33, 6.56), ("Aue", 50.59, 12.70),
    ("Dresden", 51.05, 13.74), ("Nordhorn", 52.43, 7.07), ("Kreuztal", 50.96, 7.99)]
ESPAGNE_D1 = [("Barcelona", 41.39, 2.17), ("Granollers", 41.61, 2.29), ("Logroño", 42.47, -2.45),
    ("Irun", 43.34, -1.79), ("Torrelavega", 43.35, -4.05), ("Cuenca", 40.07, -2.14),
    ("Benidorm", 38.54, -0.13), ("Valladolid", 41.65, -4.72), ("Puente Genil", 37.39, -4.77),
    ("Antequera", 37.02, -4.56), ("Guadalajara", 40.63, -3.16), ("Huesca", 42.14, -0.41),
    ("Santander", 43.46, -3.81), ("León", 42.60, -5.57), ("Nava", 41.15, -4.51), ("Cangas", 42.26, -8.78)]
ESPAGNE_D2 = [("Zaragoza", 41.65, -0.88), ("Málaga", 36.72, -4.42), ("Burgos", 42.34, -3.70),
    ("Gijón", 43.53, -5.66), ("Valencia", 39.47, -0.38), ("Sevilla", 37.39, -5.98), ("Palma", 39.57, 2.65),
    ("Ciudad Real", 38.99, -3.93), ("Oviedo", 43.36, -5.85), ("Pontevedra", 42.43, -8.65),
    ("Barakaldo", 43.30, -2.99), ("Alcobendas", 40.54, -3.64), ("Alicante", 38.35, -0.48),
    ("Getafe", 40.31, -3.73), ("Córdoba", 37.89, -4.78), ("Pamplona", 42.81, -1.64)]
# Autres pays : les clubs qui reviennent souvent en coupe d'Europe (une seule division chacun).
AUTRES = {
    "HUN": ("Hongrie", [("Veszprém", 47.09, 17.91, 2.2), ("Szeged", 46.25, 20.15, 1.6), ("Tatabánya", 47.58, 18.39, 0),
                         ("Budapest", 47.50, 19.04, 0.2), ("Balatonfüred", 46.96, 17.89, -0.3), ("Gyöngyös", 47.78, 19.93, -0.6)]),
    "POL": ("Pologne", [("Kielce", 50.87, 20.63, 1.8), ("Płock", 52.55, 19.71, 1.0), ("Gdańsk", 54.35, 18.65, -0.3),
                         ("Zabrze", 50.32, 18.79, -0.4), ("Puławy", 51.42, 21.97, -0.6), ("Głogów", 51.66, 16.08, -0.8)]),
    "DEN": ("Danemark", [("Aalborg", 57.05, 9.92, 1.6), ("Skjern", 55.95, 8.50, 0.4), ("Gudme", 55.15, 10.71, 0.7),
                          ("Bjerringbro", 56.38, 9.66, 0.3), ("Holstebro", 56.36, 8.62, -0.2), ("Fredericia", 55.57, 9.75, 0.5)]),
    "POR": ("Portugal", [("Lisboa", 38.72, -9.14, 1.0), ("Porto", 41.15, -8.61, 0.9), ("Braga", 41.55, -8.42, -0.3),
                          ("Avanca", 40.81, -8.57, -0.6), ("Póvoa de Varzim", 41.38, -8.76, -0.6), ("Madeira", 32.65, -16.91, -0.8)]),
    "NOR": ("Norvège", [("Trondheim", 63.43, 10.39, 1.2), ("Elverum", 60.88, 11.56, 0.4), ("Drammen", 59.74, 10.20, -0.3),
                         ("Bergen", 60.39, 5.32, -0.2), ("Kristiansand", 58.15, 7.99, -0.5), ("Oslo", 59.91, 10.75, -0.4)]),
    "SWE": ("Suède", [("Kristianstad", 56.03, 14.16, 0.2), ("Ystad", 55.43, 13.82, 0.0), ("Malmö", 55.60, 13.00, -0.2),
                       ("Skövde", 58.39, 13.85, -0.3), ("Göteborg", 57.71, 11.97, -0.3), ("Lund", 55.70, 13.19, -0.4)]),
    "CRO": ("Croatie", [("Zagreb", 45.81, 15.98, 0.8), ("Našice", 45.49, 18.09, 0.0), ("Poreč", 45.23, 13.59, -0.8), ("Split", 43.51, 16.44, -0.7)]),
    "MKD": ("Macédoine du Nord", [("Skopje", 41.99, 21.43, 0.3), ("Bitola", 41.03, 21.33, 0.2), ("Kumanovo", 42.13, 21.71, -0.8)]),
    "SLO": ("Slovénie", [("Celje", 46.23, 15.26, 0.4), ("Velenje", 46.36, 15.11, -0.2), ("Ljubljana", 46.06, 14.51, -0.3), ("Koper", 45.55, 13.73, -0.6)]),
    "SUI": ("Suisse", [("Schaffhausen", 47.70, 8.63, 0.3), ("Zürich", 47.37, 8.54, -0.2), ("Kriens", 47.03, 8.28, -0.4), ("Genève", 46.20, 6.15, -0.6)]),
    "ROU": ("Roumanie", [("Bucarest", 44.43, 26.10, 0.3), ("Constanța", 44.18, 28.63, -0.1), ("Cluj-Napoca", 46.77, 23.60, -0.5), ("Bacău", 46.57, 26.91, -0.6)]),
}
FORMES = {
    "GER": ["{v} Adler", "Sportfreunde {v}", "{v} Nordsterne", "{v} Falken HB", "Union {v} Handball", "{v} Löwenherz",
            "TSG {v} 07", "{v} Wikinger", "Eintracht Hand {v}", "{v} Greifen"],
    "ESP": ["{v} Toros Balonmano", "Deportivo Hand {v}", "{v} Leones", "{v} Halcones BM", "Club Atlántico {v}",
            "{v} Águilas Balonmano", "Hispania {v}", "{v} Linces"],
    "AUTRE": ["{v} Lynx", "Olimpia {v}", "{v} Comets", "Atlas {v}", "{v} Wolves HC", "{v} Titans", "Sparta {v}", "{v} Storm"],
}
PAYS = {"GER": "Allemagne", "ESP": "Espagne"}


def nom_invente(ville, pays):
    formes = FORMES.get(pays, FORMES["AUTRE"])
    return formes[zlib.crc32(ville.encode()) % len(formes)].format(v=ville)


def ajouter(monde):
    """Ajoute clubs, équipes et divisions étrangers au monde (déjà construit pour la France)."""
    clubs, equipes, divisions = monde["clubs"], monde["equipes"], monde["divisions"]
    for c in clubs:
        c.append("FRA")
        c.append(0)
    def division(nom, niveau, pays, villes, bonus_defaut=0.0):
        ids = []
        for v in villes:
            ville, lat, lon = v[0], v[1], v[2]
            bonus = v[3] if len(v) > 3 else bonus_defaut
            clubs.append([nom_invente(ville, pays), ville, -1, -1, lat, lon, pays, bonus])
            equipes.append([len(clubs) - 1, 1])
            ids.append(len(equipes) - 1)
        divisions.append({"niveau": niveau, "nom": nom, "ligue": -1, "comite": -1, "pays": pays,
                          "poules": [{"nom": "Poule unique", "e": ids}]})
    division("1re division allemande", 1, "GER", ALLEMAGNE_D1, 0.4)
    division("2e division allemande", 2, "GER", ALLEMAGNE_D2, 0.2)
    division("1re division espagnole", 1, "ESP", ESPAGNE_D1, -0.3)
    division("2e division espagnole", 2, "ESP", ESPAGNE_D2, -0.4)
    for code, (nom, villes) in AUTRES.items():
        division(f"Championnat de {nom}", 1, code, villes)
    for d in divisions:
        d.setdefault("pays", "FRA")
    # Le Barcelone inventé reste un géant d'Europe.
    for c in clubs:
        if c[1] == "Barcelona":
            c[7] = 2.4
        if c[1] in ("Kiel", "Magdeburg", "Berlin", "Flensburg"):
            c[7] = 1.3
