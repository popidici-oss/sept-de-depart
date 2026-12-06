#!/usr/bin/env python3
"""Construit la pyramide du jeu (assets/monde.json) à partir des données FFHB récupérées.

- garde les championnats seniors masculins (on écarte jeunes, féminines, coupes, loisirs…) ;
- range chaque championnat à son niveau : 1 et 2 = pros, 3 à 5 = N1, N2, N3,
  puis les niveaux régionaux de chaque ligue, puis les niveaux départementaux ;
- regroupe les équipes par club (équipes réserves « 2 », « 3 »…) ;
- renomme les clubs pros : on garde la ville, on invente le reste du nom ;
- place chaque club sur la carte (coordonnées du comité ou de la ligue).
"""
import json, re, unicodedata, zlib
from collections import Counter, defaultdict

D = json.load(open("ffhb_seniors_masculins.json", encoding="utf-8"))
S = json.load(open("structures.json", encoding="utf-8"))
import departements
_comps, INVENTES = departements.competitions_inventees()
D["competitions"] += _comps
for _s in S["departemental"]:
    if _s["libelle"] in departements.POSITIONS:
        _s["latitude"], _s["longitude"] = departements.POSITIONS[_s["libelle"]]


def nom_equipe_propre(n):
    """Noms d'équipes du Nord, de la Vienne et d'Occitanie : « SG 3 MARCQ HB (FG) » -> « MARCQ HB »."""
    n = re.sub(r"[_\s]+", " ", n.upper().replace("’", "")).strip()
    n = re.sub(r"\(FG\)", "", n)
    n = re.sub(r"^(SENIORS?|SG|SB|SM)\s*-?\s*([A-C1-4]\b)?\s*-?\s*", "", n)
    n = re.sub(r"\s*(-\s*)?\b(SG|SM|S)\d\b.*$", "", n)
    n = re.sub(r"\s*\+16.*$|\s+SENIORS?$|\s+SG$|\s*-\s*\d$", "", n)
    return n.strip(" -")


for _c in D["competitions"]:
    _t = _c["titre"] = re.sub(r"\s+", " ", _c["titre"] or "")
    if re.search(r"\+16 ANS M (PRE|EXC)|PLUS DE 16 M - \dDT|DIVISION M - VIENNE", _t):
        for _e in _c["equipes"]:
            _res = re.search(r"(\d)\D*$", re.sub(r"\+16.*|\dDT|\(FG\)", "", _e["nom"]))
            _e["nom"] = nom_equipe_propre(_e["nom"])
            if _res and not re.search(r"\d$", _e["nom"]):
                _e["nom"] += " " + _res.group(1)

OUTRE_MER = ("MARTINIQUE", "REUNION", "MAYOTTE", "CALEDONIE", "GUADELOUPE", "GUYANE",
             "LIGUE REGIONALE DE HANDBALL", "POLYNESIE", "TAHITI")

AUTRE = re.compile(r"COUPE|CHALLENGE|CORPO|VETERAN|FAUTEUIL|ADAPTE|INTERCOMIT|INTERBASSIN|"
                   r"INTERDEP|TOURNOI|TROPHEE|HAND PASSION|1ER PAS|LOISIR|\bICR\b|\bIDR\b|\bTQ\b|"
                   r"SUPER|INTERCOM|\bCDL\b|SELECT|BEACH|HAND 4|SPORTCOM|\bCPE\b")
FEMININ = re.compile(r"\+16 ?F\b|\bF ?\+16|\bDTF\b|\bSF\b|FEMIN|\bF ?-? ?1\d|-1\dF|\bN3F|NATIONALE 3F|"
                     r"DIVISION F\b|P16F|C-DEPF|\bF$|\bF \-|BUTAGAZ|D2 FEMININE|FILLE|DAMES")
JEUNES = re.compile(r"-\s?1\d|\bU ?\d{1,2}\b|\bM ?1\d\b|(?<![+\d])\b1\dM\b|(?<!\+)(?<!PLUS DE )\b1\d ?ANS|"
                    r"MOINS|C-DEPU|\b1\d ELITE|\bU9\b|20\d\d-20\d\d [MF]\b|\b201\d\b|-\d\d?[MFG]\b|M11")
MASC = re.compile(r"MASC|GARCON|\bSM\b|\bSH\b|DTM|D\dM|\+16 ?M|M ?\+16|P16 ?M|SENIOR|PRDM|\bEDM\b|"
                  r"\+16 ANS M (?:PRE|EXC)|PLUS DE 16 M\b|DIVISION M - |STARLIGUE|PROLIGUE|NATIONALE [123] MASC|D\d ?MASC|\bD\dM\d\d|PRENATIONALE M$|\bSH\b")


def senior_masculin(c):
    t = (c["titre"] or "").upper()
    st = (c["sous_titre"] or "").upper()
    if any(o in st for o in OUTRE_MER):
        return False
    if AUTRE.search(t) or FEMININ.search(t) or JEUNES.search(t):
        return False
    return bool(MASC.search(t))


def rang_regional(t):
    if re.search(r"PRE ?-?NATIONAL", t) or re.search(r"REGIONALE 1\b", t):
        return 1
    if "EXCELLENCE" in t or re.search(r"REGIONALE 2\b", t):
        return 2
    if "HONNEUR" in t or re.search(r"REGIONALE 3\b", t):
        return 3
    if re.search(r"\b1E?R?E? DIVISION", t):
        return 4
    if re.search(r"\b2E?M?E? DIVISION", t):
        return 5
    return 6


def rang_departemental(t):
    t2 = re.sub(r"^\d\d-\d\d ", "", t)  # « 67-01 » : numéro de comité et de compétition
    t2 = re.sub(r"\+16|P16|M\+16|\b\d\d\b(?= ?$)", " ", t2)
    if re.search(r"PRE[ -]?REG", t2):
        return 0
    if "HONNEUR EXCELLENCE" in t2:
        return 1.5
    if "EXCELLENCE" in t2 or re.search(r"\bEDM\b", t2):
        return 1
    if "BRASSAGE" in t2:
        return 1.2
    if "HONNEUR" in t2:
        return 2
    if "PROMOTION" in t2:
        return 3.5
    for motif in (r"\b(\d) ?(?:ERE|RE|EME|E|IEME|ME|ER)\b", r"\b(\d) ?IEME", r"DIV(?:ISION)? ?(\d)",
                  r"\bD ?(\d)", r"\bDT ?(\d)", r"\b(\d)DTM?\b", r"DEPARTEMENTAL ?(\d)",
                  r"NIVEAU (\d)"):
        m = re.search(motif, t2)
        if m:
            return int(m.group(1))
    return 1


# ---------------------------------------------------------------- noms

MINUSCULES = {"DE", "DU", "DES", "LE", "LA", "LES", "SUR", "EN", "ET", "AU", "AUX", "SOUS", "LEZ", "LES"}
SIGLES_LONGS = {"USO", "ASL", "CSL", "ASA", "USC", "ESC", "ASC", "OSC", "USB", "ESB", "HBO","ASPTT", "USAM", "AURA", "ASBTP", "HBCC", "CSMA", "ASCO", "ASUL", "CSAKB", "ESBM", "OHB",
                "PSG", "ASM", "USM", "ESM", "UMS", "SMEC", "CJF", "JSA", "AJA", "ASLM", "USEP", "ASCM"}


def beau(nom):
    """« HBC ST NICOLAS D'ALIERMONT » -> « HBC St Nicolas d'Aliermont »."""
    mots = []
    for i, m in enumerate(nom.split()):
        if m in ("EST", "SUD", "NORD", "OUEST", "VAL", "MER", "PAYS"):
            mots.append(m.capitalize())
            continue
        if m in SIGLES_LONGS or (len(m) <= 3 and m not in MINUSCULES and m not in ("ST", "STE")
                                and not re.search(r"[AEIOUY]", m[1:] if len(m) > 2 else "")):
            mots.append(m)
            continue
        if m in MINUSCULES and i > 0:
            mots.append(m.lower())
            continue
        if m in ("ST", "STE"):
            mots.append(m.capitalize())
            continue

        def cap(x):
            if "'" in x:
                a, b = x.split("'", 1)
                return (a.lower() if len(a) == 1 and i > 0 else a.capitalize()) + "'" + cap(b)
            return x[:1].upper() + x[1:].lower()

        mots.append("-".join(cap(x) for x in m.split("-")))
    return " ".join(mots)


def nettoyer(nom):
    n = re.sub(r"\s+", " ", nom.upper()).strip()
    n = re.sub(r"^P16M? \w+ - ", "", n)
    for _ in range(3):
        n = re.sub(r"\s*\((?:FG|\w)\)$", "", n).strip()
        n = re.sub(r"\s(N[123]M|SM\d?(?: \w+)?|SG\d?|\+16M?|PNM|HON|EXC|PREN?|\d[A-Z]?|[A-Z]|\d [A-Z])$", "", n).strip()
    return n


def reserve(nom):
    m = re.search(r"\s(\d)$", nom.strip()) or re.search(r"\((\d)\)$", nom.strip())
    return int(m.group(1)) if m else 1


# Les clubs pros : on garde la ville et on invente le reste du nom.
VILLES_PROS = {
    "SELESTAT ALSACE": "Sélestat", "CESSON RENNES METROPOLE": "Cesson-Rennes",
    "CHARTRES METROPOLE": "Chartres", "SARAN LOIRET": "Saran", "SAINT RAPHAEL VAR": "Saint-Raphaël",
    "CHAMBERY SAVOIE MB": "Chambéry", "DUNKERQUE GRAND LITTORAL": "Dunkerque",
    "NIMES USAM GARD": "Nîmes", "MONTPELLIER": "Montpellier", "LIMOGES": "Limoges",
    "CAEN HANDBALL": "Caen", "HBC NANTES": "Nantes", "TREMBLAY-EN-FRANCE": "Tremblay-en-France",
    "PARIS SAINT-GERMAIN": "Paris", "AIX PROVENCE UNIVERSITE CLUB": "Aix-en-Provence",
    "TOULOUSE FENIX": "Toulouse", "BILLERE HANDBALL PAU PYRENEES": "Billère",
    "HANDBALL CLUB COURNON D'AUVERGNE": "Cournon-d'Auvergne", "DIJON METROPOLE": "Dijon",
    "DRAGUIGNAN VAR HANDBALL": "Draguignan", "VALENCE HANDBALL": "Valence",
    "GRAND BESANCON DOUBS HANDBALL": "Besançon", "FRONTIGNAN THAU": "Frontignan",
    "SARREBOURG MOSELLE SUD HANDBALL": "Sarrebourg", "JS CHERBOURGEOISE MANCHE HB": "Cherbourg",
    "PONTAULT-COMBAULT HANDBALL": "Pontault-Combault", "US CRETEIL HANDBALL": "Créteil",
    "IVRY UNION SPORTIVE": "Ivry", "MASSY ESSONNE HB": "Massy", "US SAINTES HANDBALL": "Saintes",
    "ISTRES PROVENCE HANDBALL": "Istres", "ELITE VAL-D'OISE": "Val-d'Oise",
}
FORMES_PROS = ["Olympique {v}", "Racing {v}", "{v} Atlas Handball", "Élan {v}", "{v} Titans HB",
               "Entente {v}", "{v} Hand Avenir", "Cercle {v}", "{v} Vikings", "Avenir {v}",
               "{v} Lions Handball", "Stade {v} Hand", "{v} Hand Métropole", "Sporting {v}",
               "{v} Comètes HB", "Union {v} Hand"]


def nom_pro(ville, original):
    i = zlib.crc32(ville.encode()) % len(FORMES_PROS)
    for k in range(len(FORMES_PROS)):
        f = FORMES_PROS[(i + k) % len(FORMES_PROS)]
        mots = {w.upper() for w in f.replace("{v}", "").split()}
        if not mots & set(original.upper().split()):
            return f.format(v=ville)
    return f"{ville} HB"


# ---------------------------------------------------------------- tri

def sans_accents(s):
    return unicodedata.normalize("NFD", s).encode("ascii", "ignore").decode().upper()


ligues = {s["libelle"]: s for s in S["regional"] if not any(o in s["libelle"] for o in OUTRE_MER)}
comites = {s["libelle"]: s for s in S["departemental"]}

retenues = [c for c in D["competitions"] if senior_masculin(c)]
NATIONAL = {"STARLIGUE": 1, "PROLIGUE": 2, "NATIONALE 1 MASC": 3, "NATIONALE 2 MASC": 4,
            "NATIONALE 3 MASC": 5}
NOMS_NAT = {1: "Division 1 Élite", 2: "Division 2 Pro", 3: "Nationale 1", 4: "Nationale 2",
            5: "Nationale 3"}

divisions = []  # (zone, rang, competition)
for c in retenues:
    t = (c["titre"] or "").upper()
    if c["type"] == "national":
        n = next((v for k, v in NATIONAL.items() if k in t), None)
        if n:
            divisions.append(("national", n, c))
    elif c["type"] == "regional":
        if c["sous_titre"] in ligues:
            divisions.append(("L:" + c["sous_titre"], rang_regional(t), c))
    else:
        if c["sous_titre"] in comites:
            divisions.append(("C:" + c["sous_titre"], rang_departemental(t), c))

# Rangs locaux -> niveaux 1, 2, 3… dans chaque zone.
par_zone = defaultdict(list)
for z, r, c in divisions:
    par_zone[z].append((r, c))
niv_regionaux = {}
for z, l in par_zone.items():
    rangs = sorted({r for r, _ in l})
    if z.startswith("L:"):
        niv_regionaux[z[2:]] = len(rangs)

monde_div = []
for z, l in sorted(par_zone.items()):
    rangs = sorted({r for r, _ in l})
    for r, c in l:
        local = rangs.index(r) + 1
        if z == "national":
            niveau, ligue, comite = r, None, None
        elif z.startswith("L:"):
            niveau, ligue, comite = 5 + local, z[2:], None
        else:
            comite = z[2:]
            ligue = comites[comite].get("ligueLibelle")
            niveau = 5 + niv_regionaux.get(ligue, 3) + local
        monde_div.append({"niveau": niveau, "local": local, "ligue": ligue, "comite": comite, "c": c})

# Deux championnats au même rang dans une zone (ex. « Honneur » A et B) : on les fusionne.
fusion = defaultdict(list)
for d in monde_div:
    fusion[(d["niveau"], d["ligue"], d["comite"])].append(d)

# ---------------------------------------------------------------- clubs et équipes

equipes = {}  # ext_equipeId -> équipe
clubs = {}  # ext_structureId -> club
for d in monde_div:
    for e in d["c"]["equipes"]:
        if not e["id"] or e["id"] in equipes:
            continue
        cl = clubs.setdefault(e["club"], {"id": e["club"], "noms": [], "comites": Counter(),
                                          "ligues": Counter(), "niveaux": []})
        cl["noms"].append((d["niveau"], e["nom"]))
        if d["comite"]:
            cl["comites"][d["comite"]] += 1
        if d["ligue"]:
            cl["ligues"][d["ligue"]] += 1
        cl["niveaux"].append(d["niveau"])
        equipes[e["id"]] = {"club": e["club"], "res": reserve(e["nom"]), "brut": e["nom"], "niv": d["niveau"]}

# Un club = une seule équipe première : les autres équipes deviennent ses réserves (2, 3…),
# numérotées de la plus haute division à la plus basse.
par_club = defaultdict(list)
for eid, e in equipes.items():
    par_club[e["club"]].append(eid)
for ids in par_club.values():
    ids.sort(key=lambda i: (equipes[i]["niv"], equipes[i]["res"]))
    for n, i in enumerate(ids, 1):
        equipes[i]["res"] = n

# Comité de chaque club : numéro FFHB, sinon championnat senior, sinon ses jeunes et ses coupes,
# sinon ses voisins de numérotation (les numéros se suivent par département).
vus = defaultdict(Counter)
for c in D["competitions"]:
    if c["type"] == "departemental" and c["sous_titre"] in comites:
        for e in c["equipes"]:
            vus[e["club"]][c["sous_titre"]] += 1
connus = sorted((int(i), n.most_common(1)[0][0]) for i, n in vus.items() if i and i.isdigit() and int(i) < 3600)


def comite_de(cl):
    i = cl["id"]
    if departements.comite_du_club(i):
        return departements.comite_du_club(i)
    for compte in (cl["comites"], vus[i]):
        if compte:
            return compte.most_common(1)[0][0]
    if i.isdigit() and int(i) < 3600:
        avant = [c for n, c in connus if n < int(i)][-1:]
        apres = [c for n, c in connus if n > int(i)][:1]
        if avant and avant == apres:
            return avant[0]
    return None


for cl in clubs.values():
    # Le nom de l'équipe qui joue le plus haut (souvent le plus complet).
    meilleur = min(cl["noms"], key=lambda x: (x[0], reserve(x[1]), len(x[1])))[1]
    base = nettoyer(re.sub(r"\s\d$", "", meilleur.strip()))
    cl["brut"] = base
    if min(cl["niveaux"]) <= 2:
        ville = next((v for k, v in VILLES_PROS.items() if base.startswith(k)), None)
        cl["nom"] = nom_pro(ville, base) if ville else beau(base)
        cl["ville"] = ville
    else:
        cl["nom"] = beau(base)
    comite = comite_de(cl)
    ligue = (cl["ligues"].most_common(1)[0][0] if cl["ligues"]
             else (comites[comite].get("ligueLibelle") if comite else None))
    if cl["id"] == "1925":  # Hennebont-Lochrist
        ligue = next(l for l in ligues if "BRETAGNE" in l)
    cl["nom"] = re.sub(r"Handbal$", "Handball", cl["nom"].strip(" -"))
    cl["comite"], cl["ligue"] = comite, ligue
    src = comites.get(comite) or ligues.get(ligue)
    cl["lat"] = float(src["latitude"]) if src and src.get("latitude") else None
    cl["lon"] = float(src["longitude"]) if src and src.get("longitude") else None

    if cl["id"] in INVENTES:
        cl.update(INVENTES[cl["id"]])

# Clubs sans position (clubs nationaux sans réserve connue) : moyenne de leur poule.
sortie_div = []
for (niveau, ligue, comite), ds in sorted(fusion.items(), key=lambda x: (x[0][0], x[0][1] or "", x[0][2] or "")):
    c0 = ds[0]["c"]
    poules = []
    for d in ds:
        c = d["c"]
        par_poule = defaultdict(list)
        for e in c["equipes"]:
            if e["id"] in equipes:
                par_poule[e["poule"]].append(e["id"])
        noms_poules = {p.get("id"): p.get("libelle") or p.get("nom") for p in c["poules"]}
        for pid, ids in par_poule.items():
            if len(ids) >= 4:
                poules.append({"nom": noms_poules.get(pid) or f"Poule {len(poules) + 1}",
                               "equipes": sorted(set(ids), key=ids.index)})
    if not poules:
        continue
    t0 = (c0["titre"] or "").upper()
    if niveau <= 5:
        nom = NOMS_NAT[niveau]
    elif comite is None:
        r = rang_regional(t0)
        if "PREREGIONALE" in t0:
            nom = "Pré-régionale " + str(r - 3)
        elif "REGIONALE " in t0 and re.search(r"REGIONALE [123]\b", t0):
            nom = "Régionale " + re.search(r"REGIONALE ([123])\b", t0).group(1)
        else:
            nom = {1: "Prénationale", 2: "Excellence régionale", 3: "Honneur régional",
                   4: "1re division territoriale", 5: "2e division territoriale"}.get(r, "Régionale")
    else:
        r = rang_departemental(t0)
        nom = {0: "Pré-régionale", 1.5: "Honneur-Excellence départementale", 1.2: "Brassage départemental",
               3.5: "Promotion départementale"}.get(r)
        if nom is None:
            if "EXCELLENCE" in t0 or re.search(r"\bEDM\b", t0):
                nom = "Excellence départementale"
            elif "HONNEUR" in t0:
                nom = "Honneur départemental"
            else:
                nom = f"Départementale {int(r)}"
    sortie_div.append({"niveau": niveau, "nom": nom, "ligue": ligue, "comite": comite, "poules": poules})

for d in sortie_div:
    for p in d["poules"]:
        pos = [(clubs[equipes[e]["club"]]["lat"], clubs[equipes[e]["club"]]["lon"]) for e in p["equipes"]
               if clubs[equipes[e]["club"]]["lat"] is not None]
        for e in p["equipes"]:
            cl = clubs[equipes[e]["club"]]
            if cl["lat"] is None and pos:
                cl["lat"] = round(sum(x for x, _ in pos) / len(pos), 3)
                cl["lon"] = round(sum(y for _, y in pos) / len(pos), 3)

# Poules trop petites (premières phases « de brassage ») : on regroupe la division en poules
# d'une douzaine d'équipes, de l'ouest vers l'est.
for d in sortie_div:
    total = sum(len(p["equipes"]) for p in d["poules"])
    if total / len(d["poules"]) >= 8:
        continue
    toutes = [e for p in d["poules"] for e in p["equipes"]]
    toutes.sort(key=lambda e: clubs[equipes[e]["club"]]["lon"] or 0)
    k = max(1, round(total / 12))
    taille = -(-total // k)
    d["poules"] = [{"nom": "Poule unique" if k == 1 else f"Poule {chr(65 + i)}",
                    "equipes": toutes[i * taille:(i + 1) * taille]} for i in range(k)]

def zone_propre(nom):
    n = sans_accents(nom)
    n = re.sub(r"^(LIGUE|COMITE)( REGIONALE| DEPARTEMENTAL| DEPARTEMENTALE)?( DE HANDBALL| DE HAND)?\s+", "", n)
    n = re.sub(r"^(DE LA |DE L'|DES |DU |DE |D')", "", n)
    n = re.sub(r"\s+(DE HANDBALL|DE HAND BALL|HANDBALL)$", "", n)
    return beau(n.strip())

# ---------------------------------------------------------------- écriture compacte

ids_clubs = sorted(clubs)
num_club = {c: i for i, c in enumerate(ids_clubs)}
ids_eq = sorted(equipes)
num_eq = {e: i for i, e in enumerate(ids_eq)}
liste_ligues = sorted(ligues)
liste_comites = sorted(comites)
monde = {
    "saison": D["saison"],
    "ligues": [[zone_propre(l), float(ligues[l]["latitude"] or 0),
                float(ligues[l]["longitude"] or 0)] for l in liste_ligues],
    "comites": [[zone_propre(c),
                 liste_ligues.index(comites[c]["ligueLibelle"]) if comites[c].get("ligueLibelle") in ligues else -1,
                 float(comites[c]["latitude"] or 0), float(comites[c]["longitude"] or 0)]
                for c in liste_comites],
    # club : nom, ville (pros), n° de ligue, n° de comité, latitude, longitude
    "clubs": [[clubs[c]["nom"], clubs[c].get("ville"),
               liste_ligues.index(clubs[c]["ligue"]) if clubs[c]["ligue"] in ligues else -1,
               liste_comites.index(clubs[c]["comite"]) if clubs[c]["comite"] in comites else -1,
               clubs[c]["lat"], clubs[c]["lon"]] for c in ids_clubs],
    # équipe : n° de club, numéro d'équipe (1 = équipe première, 2 = réserve…)
    "equipes": [[num_club[equipes[e]["club"]], equipes[e]["res"]] for e in ids_eq],
    "divisions": [{"niveau": d["niveau"], "nom": d["nom"],
                   "ligue": liste_ligues.index(d["ligue"]) if d["ligue"] in ligues else -1,
                   "comite": liste_comites.index(d["comite"]) if d["comite"] in comites else -1,
                   "poules": [{"nom": beau(p["nom"]), "e": [num_eq[e] for e in p["equipes"]]} for p in d["poules"]]}
                  for d in sortie_div],
}
import os
import etranger
etranger.ajouter(monde)
os.makedirs("../assets", exist_ok=True)
json.dump(monde, open("../assets/monde.json", "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

# Bilan lisible
print(len(retenues), "championnats seniors masculins ;", len(sortie_div), "divisions ;",
      sum(len(p["e"]) for d in monde["divisions"] for p in d["poules"]), "équipes en poule ;",
      len(clubs), "clubs")
for d in monde["divisions"]:
    z = monde["ligues"][d["ligue"]][0] if d["ligue"] >= 0 else ""
    z += " / " + monde["comites"][d["comite"]][0] if d["comite"] >= 0 else ""
    print(f'{d["niveau"]:2d} {d["nom"][:45]:45s} {z[:40]:40s} {len(d["poules"])} poules, '
          f'{sum(len(p["e"]) for p in d["poules"])} équipes')
