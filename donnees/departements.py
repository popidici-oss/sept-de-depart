"""Départements : rattachement des clubs à leur comité, et clubs inventés là où la FFHB ne
publie aucun championnat senior masculin (vraies villes, noms de clubs inventés)."""
import zlib

# Les numéros de club FFHB se suivent par département : (premier, dernier, comité).
TRANCHES = [
    (1574, 1580, "COMITE DU LOT ET GARONNE"),
    (1625, 1626, "COMITE DE L'ALLIER"), (1627, 1627, "COMITE DU PUY DE DOME"), (1628, 1632, "COMITE DE L'ALLIER"),
    (1635, 1647, "COMITE DU CANTAL"), (1651, 1671, "COMITE DEPARTEMENTAL DE HANDBALL DE LA HAUTE LOIRE"),
    (1672, 1685, "COMITE DU PUY DE DOME"), (1691, 1730, "COMITE DE COTE D'OR"), (1731, 1737, "COMITE DE LA NIEVRE"),
    (1740, 1753, "COMITE DE HANDBALL DE SAONE-ET- LOIRE"), (1755, 1761, "COMITE DE L'YONNE"),
    (2177, 2209, "COMITE DROME - ARDECHE DE HANDBALL"), (2214, 2240, "COMITE ISERE HANDBALL"),
    (2244, 2258, "COMITE DE SAVOIE"), (2259, 2278, "COMITE DE HAUTE SAVOIE"), (2280, 2341, "COMITE NORD DE HANDBALL"),
    (2343, 2373, "COMITE DU PAS DE CALAIS"), (2375, 2403, "COMITE DU DOUBS"), (2409, 2420, "COMITE DU JURA"),
    (2421, 2432, "COMITE DE HAUTE SAONE"), (2434, 2438, "COMITE DU NORD FRANCHE-COMTE"),
    (2439, 2450, "COMITE DE L'AUDE"), (2456, 2477, "COMITE DU GARD"), (2487, 2513, "COMITE DE L'HERAULT"),
    (2518, 2518, "COMITE DU GARD"),  # la Lozère est rattachée au Gard
    (2523, 2532, "COMITE DES PYRENEES ORIENTALES"), (2692, 2704, "COMITE DE L'AIN"), (2706, 2724, "COMITE DE LA LOIRE"),
    (2725, 2765, "COMITE DU RHONE - METROPOLE DE LYON HANDBALL"), (3511, 3511, "COMITE DES ALPES DE HAUTE PROVENCE"),
    (3514, 3516, "COMITE DES HAUTES ALPES"), (3595, 3597, "COMITE DE HAUTE GARONNE"),  # Ariège comprise
    (2920, 2920, "COMITE DE LOIRE ATLANTIQUE"), (3598, 3605, "COMITE DE L'AVEYRON"), (3612, 3640, "COMITE DE HAUTE GARONNE"), (3641, 3644, "COMITE DU GERS"),
    (3645, 3648, "COMITE DU LOT"), (3651, 3657, "COMITE DES HAUTES PYRENEES"), (3660, 3667, "COMITE DU TARN"),
    (3670, 3672, "COMITE DU TARN ET GARONNE"),
] + [(n, n, c) for c, l in {
    "COMITE DES PYRENEES ORIENTALES": (3703, 10374), "COMITE DES HAUTES PYRENEES": (3803, 10300, 11865),
    "COMITE DE L'HERAULT": (3881, 10268, 10313), "COMITE DE HAUTE GARONNE": (3940, 4081, 4107, 11791),
    "COMITE DU GARD": (3983, 11750, 11864), "COMITE DU TARN": (4120, 11805),
    "COMITE DU TARN ET GARONNE": (4171, 12176), "COMITE DU LOT": (10308,), "COMITE DE L'AVEYRON": (3811, 11861),
    "COMITE DE L'AUDE": (4167, 12148),
}.items() for n in l]


def comite_du_club(club):
    if not str(club).isdigit():
        return None
    return next((c for a, b, c in TRANCHES if a <= int(club) <= b), None)


# Comités que la FFHB place par erreur à Paris.
POSITIONS = {"COMITE DE HAUTE GARONNE": (43.6045, 1.444), "COMITE DE L'AVEYRON": (44.351, 2.573),
             "COMITE DE L'OISE": (49.417, 2.42)}

# Comités sans aucun championnat senior masculin publié : villes réelles, clubs inventés.
INVENTES = {
    "COMITE DE L'AUBE DE HANDBALL": [
        ("Bar-sur-Aube", 48.233, 4.706), ("Les Riceys", 47.993, 4.368), ("Brienne-le-Château", 48.394, 4.526),
        ("Villenauxe-la-Grande", 48.583, 3.55), ("Arcis-sur-Aube", 48.536, 4.141), ("Vendeuvre-sur-Barse", 48.237, 4.468),
        ("Aix-en-Othe", 48.223, 3.734), ("Méry-sur-Seine", 48.511, 3.893), ("Lusigny-sur-Barse", 48.253, 4.268),
        ("Piney", 48.365, 4.333)],
    "COMITE DE L'INDRE": [
        ("Châteauroux", 46.811, 1.691), ("Issoudun", 46.948, 1.993), ("Le Blanc", 46.633, 1.063),
        ("Argenton-sur-Creuse", 46.588, 1.52), ("La Châtre", 46.582, 1.987), ("Buzançais", 46.889, 1.419),
        ("Déols", 46.83, 1.705), ("Valençay", 47.16, 1.563), ("Levroux", 46.98, 1.613), ("Ardentes", 46.742, 1.833)],
    "COMITE DE PARIS": [
        ("Belleville", 48.872, 2.385), ("Batignolles", 48.887, 2.316), ("Montmartre", 48.886, 2.341),
        ("Bercy", 48.838, 2.382), ("Grenelle", 48.85, 2.292), ("Charonne", 48.855, 2.4), ("Vaugirard", 48.84, 2.3),
        ("La Villette", 48.889, 2.379), ("Gobelins", 48.834, 2.353), ("Montparnasse", 48.842, 2.322),
        ("Auteuil", 48.848, 2.262), ("Ménilmontant", 48.866, 2.394)],
    "COMITE DES ALPES DE HAUTE PROVENCE": [
        ("Manosque", 43.835, 5.784), ("Sisteron", 44.196, 5.944), ("Forcalquier", 43.96, 5.781),
        ("Oraison", 43.917, 5.918), ("Château-Arnoux", 44.094, 6.008), ("Barcelonnette", 44.387, 6.652),
        ("Castellane", 43.847, 6.513), ("Riez", 43.818, 6.093)],
    "COMITE DES HAUTES ALPES": [
        ("Briançon", 44.899, 6.643), ("Laragne-Montéglin", 44.316, 5.82), ("Veynes", 44.534, 5.823),
        ("Guillestre", 44.66, 6.649), ("Chorges", 44.547, 6.277), ("Tallard", 44.462, 6.054),
        ("L'Argentière-la-Bessée", 44.794, 6.558), ("Serres", 44.429, 5.715)],
    "COMITE DU LOT ET GARONNE": [
        ("Sainte-Bazeille", 44.53, 0.098), ("Villeneuve-sur-Lot", 44.408, 0.705), ("Tonneins", 44.39, 0.309),
        ("Nérac", 44.136, 0.339), ("Penne-d'Agenais", 44.389, 0.82), ("Aiguillon", 44.3, 0.339),
        ("Sainte-Livrade-sur-Lot", 44.4, 0.591), ("Miramont-de-Guyenne", 44.603, 0.362), ("Le Passage", 44.202, 0.603),
        ("Monflanquin", 44.532, 0.767)],
}
FORMES = ["Handball Club {v}", "Entente {v} Handball", "Avenir {v}", "{v} Hand", "Réveil {v} HB", "Étoile {v}",
          "Union {v} Handball", "Amicale {v} HB", "Espérance {v}", "{v} Handball 2000", "Jeunesse {v} HB"]


def competitions_inventees():
    """Des championnats au même format que ceux de la FFHB, et les infos de chaque club."""
    comps, infos = [], {}
    for n, (comite, villes) in enumerate(INVENTES.items()):
        eq = []
        for i, (v, lat, lon) in enumerate(villes):
            cid = f"Z{n}{i:02d}"
            infos[cid] = {"nom": FORMES[(zlib.crc32(comite.encode()) + i) % (len(FORMES))].format(v=v), "ville": v,
                          "lat": lat, "lon": lon}
            eq.append({"nom": v.upper(), "poule": f"Z{n}", "club": cid, "id": "Z" + cid})
        comps.append({"type": "departemental", "titre": "1ERE DIVISION MASCULINE", "sous_titre": comite,
                      "poules": [{"id": f"Z{n}", "nom": "Poule unique"}], "equipes": eq})
    return comps, infos
