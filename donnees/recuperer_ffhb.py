#!/usr/bin/env python3
"""Récupère sur ffhandball.fr la liste des championnats SENIORS MASCULINS de la saison
en cours (national, régional, départemental), avec leurs poules et leurs équipes.

On part des plans du site prévus pour les robots (sitemaps), puis on lit une page
par compétition, lentement (une page par seconde environ).
Résultat : ffhb_seniors_masculins.json
"""
import gzip, html, json, re, sys, time, urllib.request

SITE = "https://www.ffhandball.fr"
SAISON = sys.argv[1] if len(sys.argv) > 1 else "saison-2026-2027-22"
PAUSE = 1.0
ENTETE = {"User-Agent": "Mozilla/5.0 (jeu personnel, lecture lente)", "Accept-Encoding": "gzip"}


def lire(url, essais=4):
    for i in range(essais):
        try:
            req = urllib.request.Request(url, headers=ENTETE)
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
                if r.headers.get("Content-Encoding") == "gzip":
                    data = gzip.decompress(data)
                return data.decode("utf-8", "replace")
        except Exception as e:  # noqa
            if i == essais - 1:
                print("ÉCHEC", url, e, flush=True)
                return ""
            time.sleep(5 * (i + 1))
    return ""


def composants(page):
    res = {}
    for m in re.finditer(r"<smartfire-component name='([^']+)' attributes=\"([^\"]*)\"", page):
        try:
            res[m.group(1)] = json.loads(html.unescape(m.group(2)))
        except Exception:
            pass
    return res


# Premier tri, sur l'adresse seulement : on écarte ce qui est sûrement féminin, jeunes de
# moins de 16 ans ou hors championnat. Le tri fin (+16 ans = seniors, -16 ans = jeunes)
# se fait ensuite sur le titre de chaque page.
ECARTER = re.compile(r"(fem|fille|dames|mixte|moins-de|(^|-)u-?1\d|(^|-)u-?2\d|(^|-)(9|10|11|12|13|14|15)(-ans|m|-m)?(-|$)|"
                     r"loisir|beach|sable|4x4|fit|sante|baby|ecole|mini|tournoi|trophee|amical|"
                     r"plateau|futsal|hand-a-4|handensemble|hand-fit)")


def senior_masculin(slug):
    return not ECARTER.search(slug.lower())


def main():
    index = lire(f"{SITE}/sitemap_index.xml")
    plans = [u for u in re.findall(r"<loc>([^<]+)</loc>", index) if "competitions_poules" in u]
    print(len(plans), "plans de poules", flush=True)
    competitions = {}  # url de la compétition -> type
    for p in plans:
        for u in re.findall(r"<loc>([^<]+)</loc>", lire(p)):
            m = re.match(rf"{SITE}/competitions/{SAISON}/(national|regional|departemental)/([^/]+)/poule-\d+/?$", u)
            if m and senior_masculin(m.group(2)):
                competitions[f"{SITE}/competitions/{SAISON}/{m.group(1)}/{m.group(2)}/"] = m.group(1)
        time.sleep(0.3)
    print(len(competitions), "compétitions seniors masculines retenues", flush=True)

    sortie = []
    for i, (url, typ) in enumerate(sorted(competitions.items())):
        c = composants(lire(url))
        time.sleep(PAUSE)
        sel = c.get("competitions---poule-selector", {})
        cal = c.get("competitions---calendar-button", {})
        entete = c.get("page-header", {})
        comp = {
            "url": url,
            "type": typ,
            "titre": entete.get("title"),
            "sous_titre": entete.get("subTitle"),
            "fil": [b.get("label") for b in entete.get("breadcrumb", []) or []],
            "poules": [],
            "equipes": [],
        }
        comp["poules"] = sel.get("poules") or []
        comp["phases"] = [{"id": p.get("id"), "nom": p.get("libelle")} for p in sel.get("phases") or []]
        comp["equipes"] = [
            {"nom": e.get("libelle"), "poule": e.get("pouleId"), "club": e.get("ext_structureId"),
             "id": e.get("ext_equipeId")}
            for e in cal.get("equipes", []) or []
        ]
        comp["poules"] = [{"id": p.get("id"), "ext": p.get("ext_pouleId"), "nom": p.get("libelle"),
                           "phase": p.get("phaseId")} for p in comp["poules"]]
        sortie.append(comp)
        if i % 20 == 0:
            print(i, url, len(comp["equipes"]), "équipes", flush=True)
    with open("ffhb_seniors_masculins.json", "w", encoding="utf-8") as f:
        json.dump({"saison": SAISON, "competitions": sortie}, f, ensure_ascii=False, indent=1)
    print("Terminé :", len(sortie), "compétitions,", sum(len(c["equipes"]) for c in sortie), "équipes")


if __name__ == "__main__":
    main()
