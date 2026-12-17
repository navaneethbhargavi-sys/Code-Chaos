#!/usr/bin/env python3
"""Generate seed_testing_data.sql — fictional multi-country testing dataset.

Deterministic UUIDs, fictional names only, no secrets, no real PII.
Edge cases: out-of-stock variants, unavailable appointments, conflicting
booking attempts, similar product names, missing customer info, different
prices per business, different operating hours/timezones.

Run:  python scripts/generate_seed.py > db/seed.sql
Then: run testdbstuff/db/seed.sql in Supabase SQL Editor.
"""

import uuid
from datetime import datetime, timedelta

NS = uuid.UUID("a0000000-0000-4000-8000-000000000000")


def uid(name: str) -> str:
    return str(uuid.uuid5(NS, name))


def sql_str(v) -> str:
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    return "'" + str(v).replace("'", "''") + "'"


def sql_arr(v) -> str:
    items = ", ".join(sql_str(x) for x in v)
    return f"ARRAY[{items}]::text[]"


BUSINESSES = {
    "biz_mar_fashion": ("Atlas Mode Maroc", "fashion_ecommerce", "MA", "MAD", "fr", "Africa/Casablanca", "Boutique de mode en ligne — Casablanca (fictional)"),
    "biz_mar_electron": ("TechDar Store", "electronics_retail", "MA", "MAD", "ar", "Africa/Casablanca", "Accessoires électroniques — Rabat (fictional)"),
    "biz_mar_salon": ("Salon Beauté Zellij", "beauty_salon", "MA", "MAD", "fr", "Africa/Casablanca", "Salon de beauté et cosmétiques — Marrakech (fictional)"),
    "biz_fra_rest": ("Bistrot du Coin", "restaurant", "FR", "EUR", "fr", "Europe/Paris", "Bistrot traditionnel — Paris (fictional)"),
    "biz_fra_hotel": ("Hôtel Lumière", "hotel", "FR", "EUR", "fr", "Europe/Paris", "Hôtel 4 étoiles — Lyon (fictional)"),
    "biz_ae_retail": ("Dubai Electronics", "consumer_electronics", "AE", "AED", "ar", "Asia/Dubai", "Électronique grand public — Dubaï (fictional)"),
    "biz_usa_clean": ("QuickClean Services", "cleaning_service", "US", "USD", "en", "America/New_York", "Nettoyage résidentiel — New York (fictional)"),
    "biz_egy_pharm": ("Cairo Pharmacy", "pharmacy_retail", "EG", "EGP", "ar", "Africa/Cairo", "Pharmacie de quartier — Le Caire (fictional)"),
}

ADDRESSES = {
    "biz_mar_fashion": [{"label": "main", "street": "123 Avenue Hassan II", "city": "Casablanca", "postal": "20100", "country": "MA", "region": "Grand Casablanca", "phone": "+212522000001", "email": "contact@atlasmode.test", "is_primary": True}],
    "biz_mar_electron": [
        {"label": "main", "street": "45 Avenue Mohammed V", "city": "Rabat", "postal": "10000", "country": "MA", "region": "Rabat-Salé-Kénitra", "phone": "+212537000002", "email": "info@techdar.test", "is_primary": True},
        {"label": "warehouse", "street": "Zone industrielle Sidi Bernoussi", "city": "Casablanca", "postal": "20250", "country": "MA", "region": "Grand Casablanca", "phone": "+212522000003", "email": "stock@techdar.test", "is_primary": False},
    ],
    "biz_mar_salon": [{"label": "main", "street": "8 Rue Jemaa el-Fna", "city": "Marrakech", "postal": "40000", "country": "MA", "region": "Marrakech-Safi", "phone": "+212524000004", "email": "rendez-vous@zellij.test", "is_primary": True}],
    "biz_fra_rest": [{"label": "main", "street": "15 Rue des Boulangers", "city": "Paris", "postal": "75005", "country": "FR", "region": "Île-de-France", "phone": "+33140000005", "email": "reservation@bistrotcoin.test", "is_primary": True}],
    "biz_fra_hotel": [{"label": "main", "street": "22 Rue de la République", "city": "Lyon", "postal": "69001", "country": "FR", "region": "Auvergne-Rhône-Alpes", "phone": "+33478000006", "email": "reception@hotellumiere.test", "is_primary": True}],
    "biz_ae_retail": [{"label": "main", "street": "Sheikh Zayed Road, Unit 304", "city": "Dubai", "postal": "", "country": "AE", "region": "Dubai", "phone": "+97140000007", "email": "support@dubaielec.test", "is_primary": True}],
    "biz_usa_clean": [{"label": "main", "street": "200 Broadway, Floor 2", "city": "New York", "postal": "10005", "country": "US", "region": "New York", "phone": "+12120000008", "email": "book@quickclean.test", "is_primary": True}],
    "biz_egy_pharm": [{"label": "main", "street": "15 Talaat Harb Street", "city": "Cairo", "postal": "11511", "country": "EG", "region": "Cairo Governorate", "phone": "+20200000009", "email": "info@cairopharmacy.test", "is_primary": True}],
}

POLICIES = {
    "biz_mar_fashion":   {"timezone": "Africa/Casablanca", "horizon": 30,  "min_notice": 60,  "cancel": 120, "buffer": 0,   "no_show": "none",        "ret": 7,  "ref": 14,  "resched": False},
    "biz_mar_electron":  {"timezone": "Africa/Casablanca", "horizon": 14,  "min_notice": 30,  "cancel": 60,   "buffer": 0,   "no_show": "none",        "ret": 3,  "ref": 7,   "resched": False},
    "biz_mar_salon":     {"timezone": "Africa/Casablanca", "horizon": 60,  "min_notice": 120, "cancel": 240, "buffer": 15,  "no_show": "charge_50_percent", "ret": 0, "ref": 0,  "resched": True},
    "biz_fra_rest":      {"timezone": "Europe/Paris",      "horizon": 90,  "min_notice": 120, "cancel": 180, "buffer": 30,  "no_show": "charge_full",   "ret": 0, "ref": 0,  "resched": True},
    "biz_fra_hotel":     {"timezone": "Europe/Paris",      "horizon": 180, "min_notice": 1440, "cancel": 4320, "buffer": 60, "no_show": "charge_one_night", "ret": 0, "ref": 7, "resched": True},
    "biz_ae_retail":     {"timezone": "Asia/Dubai",        "horizon": 30,  "min_notice": 60,  "cancel": 120, "buffer": 0,   "no_show": "none",        "ret": 10, "ref": 14, "resched": False},
    "biz_usa_clean":     {"timezone": "America/New_York",  "horizon": 14,  "min_notice": 180, "cancel": 360, "buffer": 30, "no_show": "charge_25_percent", "ret": 0, "ref": 0, "resched": True},
    "biz_egy_pharm":     {"timezone": "Africa/Cairo",      "horizon": 7,   "min_notice": 30,  "cancel": 60,   "buffer": 0,   "no_show": "none",        "ret": 2,  "ref": 3,  "resched": False},
}

DELIVERY_REGIONS = {
    "biz_mar_fashion": [
        {"name": "Grand Casablanca", "cities": ["Casablanca"], "countries": ["MA"], "fee": 3000, "free": 20000, "min": 2, "max": 24, "active": True},
        {"name": "Rabat-Salé", "cities": ["Rabat", "Salé"], "countries": ["MA"], "fee": 5000, "free": 35000, "min": 24, "max": 72, "active": True},
        {"name": "Reste du Maroc", "cities": [], "countries": ["MA"], "fee": 10000, "free": 60000, "min": 48, "max": 120, "active": True},
    ],
    "biz_mar_electron": [
        {"name": "Casablanca", "cities": ["Casablanca"], "countries": ["MA"], "fee": 0, "free": 0, "min": 1, "max": 6, "active": True},
        {"name": "Grand Maroc", "cities": [], "countries": ["MA"], "fee": 7000, "free": 150000, "min": 24, "max": 96, "active": True},
    ],
    "biz_ae_retail": [
        {"name": "Dubaï", "cities": ["Dubai"], "countries": ["AE"], "fee": 0, "free": 0, "min": 1, "max": 4, "active": True},
        {"name": "Émirats", "cities": [], "countries": ["AE"], "fee": 1500, "free": 20000, "min": 24, "max": 48, "active": True},
    ],
    "biz_egy_pharm": [
        {"name": "Le Caire", "cities": ["Cairo", "Giza"], "countries": ["EG"], "fee": 2000, "free": 50000, "min": 2, "max": 12, "active": True},
    ],
}

PRODUCTS = {
    "biz_mar_fashion": [
        ("Tunique marocaine", "vetements_femme", "TM-001", 18000, "MAD", False, "Tunique en coton biologique, coupe classique"),
        ("Tunique marocaine", "vetements_femme", "TM-001B", 18000, "MAD", False, "Tunique en coton biologique, coupe classique (similaire, référence B)"),
        ("Daba traditionnelle", "vetements_homme", "DT-002", 32000, "MAD", False, "Daba marocaine en laine, cérémonies"),
        ("Babouches cuir", "chaussures", "BB-003", 12000, "MAD", False, "Babouches en cuir tanné, pointure 40-45"),
        ("Caftan soirée", "vetements_femme", "CF-004", 85000, "MAD", True, "Caftan en soie, événements spéciaux"),
    ],
    "biz_mar_electron": [
        ("Coque téléphone", "accessoires", "CP-101", 8000, "MAD", False, "Coque de protection, compatible plusieurs modèles"),
        ("Coque téléphone", "accessoires", "CP-102", 8000, "MAD", False, "Coque de protection, version renforcée"),
        ("Chargeur USB-C", "chargeurs", "CH-201", 45000, "MAD", False, "Chargeur rapide 30W, câble inclus"),
        ("Écouteurs sans fil", "audio", "EC-301", 150000, "MAD", True, "Écouteurs true wireless, réduction de bruit"),
        ("Montre connectée", "wearables", "MW-401", 320000, "MAD", False, "Montre intelligente, suivi santé"),
        ("Haut-parleur nomade", "audio", "HS-501", 89000, "MAD", False, "Haut-parleur Bluetooth, étanche IPX7"),
    ],
    "biz_mar_salon": [
        ("Shampooing hydratant", "soins_capillaires", "SH-001", 45000, "MAD", False, "Shampooing pour cheveux secs, 500ml"),
        ("Shampooing hydratant", "soins_capillaires", "SH-002", 45000, "MAD", False, "Shampooing hydratant, version professionnelle 1L"),
        ("Crème visage éclat", "soins_visage", "CV-001", 62000, "MAD", False, "Crème hydratante jour, peaux sensibles"),
        ("Masque capillaire", "soins_capillaires", "MK-001", 58000, "MAD", False, "Masque réparateur, cheveux abîmés"),
    ],
    "biz_fra_rest": [
        ("Soupe à l'oignon", "entrees", "SO-01", 9500, "EUR", False, "Soupe à l'oignon gratinée, pain de campagne"),
        ("Steak frites", "plats", "SF-02", 18500, "EUR", False, "Steak haché, frites maison, salade"),
        ("Tarte tatin", "desserts", "TT-03", 7500, "EUR", False, "Tarte tatin aux pommes, crème anglaise"),
        ("Café gourmand", "boissons", "CG-04", 6500, "EUR", False, "Espresso avec trois mignardises"),
        ("Vin rouge maison", "boissons", "VR-05", 4200, "EUR", False, "Verre de vin rouge, région Loire"),
    ],
    "biz_fra_hotel": [
        ("Chambre classique", "hebergement", "CC-101", 120000, "EUR", False, "Chambre double, salle de bain privée, wifi"),
        ("Chambre classique", "hebergement", "CC-102", 120000, "EUR", False, "Chambre double identique, étage supérieur"),
        ("Suite exécutive", "hebergement", "SE-201", 240000, "EUR", False, "Suite avec salon, machine à café Nespresso"),
        ("Petit-déjeuner buffet", "restauration", "PD-301", 18000, "EUR", False, "Buffet continental, jus de fruits frais"),
        ("Late check-out", "services_hotel", "LC-401", 25000, "EUR", False, "Départ jusqu'à 14h00, sous réserve de disponibilité"),
    ],
    "biz_ae_retail": [
        ("Smartphone 128 Go", "telephones", "SP-001", 189900, "AED", False, "Smartphone 6.1 pouces, double SIM, 128 Go"),
        ("Smartphone 128 Go", "telephones", "SP-002", 189900, "AED", False, "Smartphone 6.1 pouces, version importée"),
        ("Écouteurs sans fil", "audio", "EC-002", 34900, "AED", False, "Écouteurs Bluetooth, boîtier de charge"),
        ("Montre intelligente", "wearables", "WT-003", 59900, "AED", False, "Montre connectée, GPS, suivi cardiaque"),
        ("Coque de protection", "accessoires", "CP-004", 8900, "AED", False, "Coque rigide, protection écran incluse"),
    ],
    "biz_usa_clean": [
        ("Nettoyage standard", "forfait_menage", "NS-001", 95000, "USD", False, "Nettoyage appartement 2 pièces, produits écologiques"),
        ("Nettoyage approfondi", "forfait_menage", "ND-002", 165000, "USD", False, "Nettoyage profond cuisine + salle de bain"),
        ("Nettoyage vitres", "option", "NV-003", 45000, "USD", False, "Lavage de vitres, jusqu'à 8 ouvertures"),
        ("Désinfection", "option", "DS-004", 75000, "USD", False, "Désinfection surfaces, virucide certifié"),
    ],
    "biz_egy_pharm": [
        ("Sirop contre la toux", "medicaments", "CT-001", 2500, "EGP", False, "Sirop expectorant, adulte, 125ml"),
        ("Sirop contre la toux", "medicaments", "CT-002", 2500, "EGP", False, "Sirop contre la toux, version pédiatrique"),
        ("Vitamine C 500mg", "complements", "VC-002", 4500, "EGP", False, "Comprimés de vitamine C, boîte de 30"),
        ("Thermomètre digital", "materiel", "TD-003", 12000, "EGP", False, "Thermomètre digital, embout souple"),
    ],
}

VARIANTS = {
    "biz_mar_fashion": {
        "Tunique marocaine": [("S", None, 12, True), ("M", None, 0, False), ("L", None, 8, True), ("XL", 20000, 5, True)],
        "Daba traditionnelle": [("M", None, 3, True), ("L", None, 0, False)],
        "Babouches cuir": [("40", None, 20, True), ("42", None, 20, True)],
        "Caftan soirée": [("unique", None, 1, False)],
    },
    "biz_mar_electron": {
        "Coque téléphone": [("iPhone 15", None, 50, True), ("Samsung S24", None, 0, False)],
        "Chargeur USB-C": [("30W", None, 30, True)],
        "Montre connectée": [("44mm", None, 5, True), ("40mm", None, 0, False)],
        "Haut-parleur nomade": [("noir", None, 15, True), ("bleu", None, 0, False)],
    },
    "biz_mar_salon": {
        "Shampooing hydratant": [("500ml", None, 25, True), ("1L", None, 0, False)],
        "Crème visage éclat": [("50ml", None, 18, True)],
        "Masque capillaire": [("200ml", None, 0, False)],
    },
    "biz_fra_rest": {
        "Soupe à l'oignon": [("standard", None, 999, True)],
        "Steak frites": [("standard", None, 999, True)],
        "Tarte tatin": [("standard", None, 999, True)],
        "Café gourmand": [("standard", None, 999, True)],
        "Vin rouge maison": [("verre", None, 999, True)],
    },
    "biz_fra_hotel": {
        "Chambre classique": [("standard", None, 999, True), ("etage_superieur", None, 999, True)],
        "Suite exécutive": [("standard", None, 999, True)],
        "Petit-déjeuner buffet": [("standard", None, 999, True)],
        "Late check-out": [("standard", None, 999, True)],
    },
    "biz_ae_retail": {
        "Smartphone 128 Go": [("noir", None, 40, True), ("blanc", None, 0, False)],
        "Écouteurs sans fil": [("standard", None, 60, True)],
        "Montre intelligente": [("44mm", None, 8, True)],
        "Coque de protection": [("universelle", None, 100, True)],
    },
    "biz_usa_clean": {
        "Nettoyage standard": [("standard", None, 999, True)],
        "Nettoyage approfondi": [("standard", None, 999, True)],
        "Nettoyage vitres": [("standard", None, 999, True)],
        "Désinfection": [("standard", None, 999, True)],
    },
    "biz_egy_pharm": {
        "Sirop contre la toux": [("adulte", None, 40, True), ("pediatrique", None, 0, False)],
        "Vitamine C 500mg": [("boite_30", None, 100, True)],
        "Thermomètre digital": [("standard", None, 25, True)],
    },
}

SERVICES = {
    "biz_mar_salon": [
        ("Coupe femme", "soins_capillaires", 45, 18000, "Coupe femme, brushing inclus"),
        ("Coupe homme", "soins_capillaires", 30, 12000, "Coupe homme, coiffage"),
        ("Manucure gel", "soins_ongles", 60, 25000, "Pose de vernis gel, longue tenue"),
        ("Soin visage éclat", "soins_visage", 75, 32000, "Soin hydratant, peaux sensibles"),
        ("Épilation sourcils", "epilation", 20, 15000, "Épilation au fil, sourcils"),
    ],
    "biz_fra_rest": [
        ("Privatisation salle", "evenementiel", 120, 250000, "Privatisation salle du bistrot, déjeuner ou dîner"),
        ("Menu dégustation", "gastronomie", 90, 85000, "Menu 5 plats, accords mets-vins en supplément"),
    ],
    "biz_fra_hotel": [
        ("Chambre avec petit-déjeuner", "hebergement", 1440, 145000, "Nuitée chambre double + petit-déjeuner buffet"),
        ("Massage en chambre", "bien_etre", 60, 95000, "Massage relaxant, directement en chambre"),
    ],
    "biz_usa_clean": [
        ("Nettoyage 2 pièces", "menage", 120, 95000, "Nettoyage complet appartement 2 pièces"),
        ("Nettoyage maison entière", "menage", 240, 185000, "Nettoyage complet maison 3-4 pièces"),
        ("Nettoyage après déménagement", "menage", 300, 280000, "Grand nettoyage avant/after emménagement"),
    ],
}

SERVICE_VARIANTS = {
    "biz_mar_salon": {
        "Coupe femme": [("avec brushing", 60, 23000), ("sans brushing", None, None)],
        "Manucure gel": [("dépose incluse", 75, 30000), ("pose seule", None, None)],
    },
    "biz_fra_rest": {
        "Menu dégustation": [("avec accord vins", 120, 125000), ("sans boisson", None, None)],
    },
    "biz_fra_hotel": {
        "Massage en chambre": [("huiles essentielles", 75, 115000), ("classique", None, None)],
    },
    "biz_usa_clean": {
        "Nettoyage 2 pièces": [("produits écologiques", None, None), ("produits classiques", None, 85000)],
    },
}

STAFF = {
    "biz_mar_fashion": [("owner.mar.fashion@test.test", "owner"), ("admin.mar.fashion@test.test", "admin")],
    "biz_mar_electron": [("owner.mar.electron@test.test", "owner"), ("staff.mar.electron@test.test", "staff")],
    "biz_mar_salon": [("owner.mar.salon@test.test", "owner"), ("admin.mar.salon@test.test", "admin"), ("staff.mar.salon.1@test.test", "staff"), ("staff.mar.salon.2@test.test", "staff")],
    "biz_fra_rest": [("owner.fra.rest@test.test", "owner"), ("admin.fra.rest@test.test", "admin"), ("staff.fra.rest.1@test.test", "staff")],
    "biz_fra_hotel": [("owner.fra.hotel@test.test", "owner"), ("admin.fra.hotel@test.test", "admin"), ("staff.fra.hotel.1@test.test", "staff"), ("staff.fra.hotel.2@test.test", "staff")],
    "biz_ae_retail": [("owner.ae.retail@test.test", "owner"), ("staff.ae.retail@test.test", "staff")],
    "biz_usa_clean": [("owner.usa.clean@test.test", "owner"), ("admin.usa.clean@test.test", "admin"), ("staff.usa.clean.1@test.test", "staff")],
    "biz_egy_pharm": [("owner.egy.pharm@test.test", "owner"), ("staff.egy.pharm@test.test", "staff")],
}

CUSTOMERS = {
    "biz_mar_fashion": [
        {"name": "Fatima Zahra Alaoui", "email": "f.alaoui@example.test", "phone": "+212611000001", "city": "Casablanca", "lang": "fr", "consent": True},
        {"name": "Youssef Benali", "email": None, "phone": "+212611000002", "city": "Rabat", "lang": "ar", "consent": False},
        {"name": "Khadija Mansouri", "email": "k.mansouri@example.test", "phone": None, "city": "Agadir", "lang": "darija", "consent": True},
        {"name": "Omar El Fassi", "email": "o.el.fassi@example.test", "phone": "+212611000004", "city": "Tanger", "lang": "fr", "consent": True},
    ],
    "biz_mar_electron": [
        {"name": "Layla Cherif", "email": "l.cherif@example.test", "phone": "+212611000011", "city": "Rabat", "lang": "ar", "consent": True},
        {"name": "Samir Idrissi", "email": "s.idrissi@example.test", "phone": "+212611000012", "city": "Casablanca", "lang": "fr", "consent": True},
        {"name": "Nadia Bennis", "email": None, "phone": None, "city": "Fès", "lang": "darija", "consent": False},
    ],
    "biz_mar_salon": [
        {"name": "Amina Tazi", "email": "a.tazi@example.test", "phone": "+212611000021", "city": "Marrakech", "lang": "fr", "consent": True},
        {"name": "Hassan Mouline", "email": "h.mouline@example.test", "phone": "+212611000022", "city": "Marrakech", "lang": "fr", "consent": True},
        {"name": "Sofia Bennani", "email": "s.bennani@example.test", "phone": None, "city": "Marrakech", "lang": "ar", "consent": True},
    ],
    "biz_fra_rest": [
        {"name": "Claire Dubois", "email": "c.dubois@example.test", "phone": "+33600000001", "city": "Paris", "lang": "fr", "consent": True},
        {"name": "Jean Moreau", "email": None, "phone": "+33600000002", "city": "Paris", "lang": "fr", "consent": False},
        {"name": "Luc Martin", "email": "l.martin@example.test", "phone": None, "city": "Versailles", "lang": "fr", "consent": True},
    ],
    "biz_fra_hotel": [
        {"name": "Élodie Laurent", "email": "e.laurent@example.test", "phone": "+33600000011", "city": "Lyon", "lang": "fr", "consent": True},
        {"name": "Thomas Petit", "email": "t.petit@example.test", "phone": "+33600000012", "city": "Marseille", "lang": "fr", "consent": True},
        {"name": "Nicolas Bernard", "email": None, "phone": None, "city": "Genève", "lang": "fr", "consent": True},
    ],
    "biz_ae_retail": [
        {"name": "Khalid Al Mansouri", "email": "k.almansouri@example.test", "phone": "+971500000001", "city": "Dubai", "lang": "ar", "consent": True},
        {"name": "Aisha Al Fahim", "email": "a.alfahim@example.test", "phone": "+971500000002", "city": "Abou Dabi", "lang": "ar", "consent": True},
        {"name": "Omar Al Sharif", "email": None, "phone": "+971500000003", "city": "Dubaï", "lang": "en", "consent": False},
    ],
    "biz_usa_clean": [
        {"name": "Jennifer Walsh", "email": "j.walsh@example.test", "phone": "+12120000001", "city": "New York", "lang": "en", "consent": True},
        {"name": "Michael Chen", "email": "m.chen@example.test", "phone": "+12120000002", "city": "Brooklyn", "lang": "en", "consent": True},
        {"name": "Sarah O'Brien", "email": None, "phone": None, "city": "Jersey City", "lang": "en", "consent": False},
    ],
    "biz_egy_pharm": [
        {"name": "Layla Ibrahim", "email": "l.ibrahim@example.test", "phone": "+20200000001", "city": "Le Caire", "lang": "ar", "consent": True},
        {"name": "Omar Hassan", "email": "o.hassan@example.test", "phone": "+20200000002", "city": "Le Caire", "lang": "ar", "consent": False},
        {"name": "Nour El-Sayed", "email": None, "phone": "+20200000003", "city": "Gizeh", "lang": "ar", "consent": True},
    ],
}

SERVICE_STAFF = {
    "biz_mar_salon": {
        "Coupe femme": ["staff.mar.salon.1@test.test", "staff.mar.salon.2@test.test"],
        "Coupe homme": ["staff.mar.salon.1@test.test"],
        "Manucure gel": ["staff.mar.salon.2@test.test"],
        "Soin visage éclat": ["staff.mar.salon.1@test.test"],
        "Épilation sourcils": ["staff.mar.salon.2@test.test"],
    },
    "biz_fra_rest": {
        "Privatisation salle": ["staff.fra.rest.1@test.test"],
        "Menu dégustation": ["staff.fra.rest.1@test.test"],
    },
    "biz_fra_hotel": {
        "Chambre avec petit-déjeuner": ["staff.fra.hotel.1@test.test", "staff.fra.hotel.2@test.test"],
        "Massage en chambre": ["staff.fra.hotel.2@test.test"],
    },
    "biz_usa_clean": {
        "Nettoyage 2 pièces": ["staff.usa.clean.1@test.test"],
        "Nettoyage maison entière": ["staff.usa.clean.1@test.test"],
        "Nettoyage après déménagement": ["staff.usa.clean.1@test.test"],
    },
}

AVAILABILITY = {
    "biz_mar_fashion": [(1,"09:00","19:00"),(2,"09:00","19:00"),(3,"09:00","19:00"),(4,"09:00","19:00"),(5,"09:00","19:00"),(6,"10:00","18:00")],
    "biz_mar_electron": [(1,"09:30","20:00"),(2,"09:30","20:00"),(3,"09:30","20:00"),(4,"09:30","20:00"),(5,"09:30","20:00"),(6,"10:00","19:00")],
    "biz_mar_salon": [(1,"09:00","19:00"),(2,"09:00","19:00"),(3,"09:00","19:00"),(4,"09:00","19:00"),(5,"09:00","17:00"),(6,"09:00","18:00")],
    "biz_fra_rest": [(1,"11:30","14:30"),(2,"11:30","14:30"),(3,"11:30","14:30"),(4,"11:30","14:30"),(5,"11:30","14:30"),(6,"12:00","14:30"),(6,"19:00","23:00"),(0,"12:00","14:30"),(0,"19:00","23:00")],
    "biz_fra_hotel": [(0,"00:00","23:59"),(1,"00:00","23:59"),(2,"00:00","23:59"),(3,"00:00","23:59"),(4,"00:00","23:59"),(5,"00:00","23:59"),(6,"00:00","23:59")],
    "biz_ae_retail": [(1,"10:00","22:00"),(2,"10:00","22:00"),(3,"10:00","22:00"),(4,"10:00","22:00"),(5,"10:00","23:00"),(6,"10:00","23:00"),(0,"10:00","22:00")],
    "biz_usa_clean": [(1,"08:00","18:00"),(2,"08:00","18:00"),(3,"08:00","18:00"),(4,"08:00","18:00"),(5,"08:00","18:00"),(6,"09:00","17:00"),(0,"09:00","17:00")],
    "biz_egy_pharm": [(1,"09:00","21:00"),(2,"09:00","21:00"),(3,"09:00","21:00"),(4,"09:00","21:00"),(5,"09:00","21:00"),(6,"09:00","20:00"),(0,"09:00","14:00")],
}

EXCEPTIONS = {
    "biz_mar_salon": [
        ("2026-12-25", True, None, None, "Fictional sample: annual closing"),
        ("2026-12-31", True, None, None, "Fictional sample: New Year closure"),
        ("2026-12-20", False, "14:00", "18:00", "Fictional sample: early close, staff training"),
    ],
    "biz_fra_rest": [
        ("2026-12-24", False, "19:00", "23:00", "Fictional sample: Christmas Eve dinner only"),
        ("2026-12-25", True, None, None, "Fictional sample: closed Christmas Day"),
    ],
    "biz_fra_hotel": [
        ("2026-12-24", True, None, None, "Fictional sample: fully booked, no availability"),
    ],
    "biz_usa_clean": [
        ("2026-12-25", True, None, None, "Fictional sample: holiday closure"),
    ],
}

lines = []
lines.append("-- =====================================================================")
lines.append("-- seed_testing_data.sql — fictional multi-country testing dataset")
lines.append("-- Generated by generate_testing_seed.py — deterministic UUIDs, no secrets")
lines.append("-- Run AFTER testdbstuff/schema/testing_extensions.sql on a fresh Supabase project")
lines.append("-- =====================================================================\n")

# ---- 1. Businesses ----
lines.append("-- 1. Businesses")
for bid, (name, industry, country, currency, language, tz, desc) in BUSINESSES.items():
    lines.append(
        f"INSERT INTO public.businesses (id, name, description, industry, status, default_currency, default_language, timezone, created_at, updated_at) "
        f"VALUES ('{uid(bid)}', {sql_str(name)}, {sql_str(desc)}, {sql_str(industry)}, 'active', {sql_str(currency)}, {sql_str(language)}, {sql_str(tz)}, '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
        f"ON CONFLICT DO NOTHING;"
    )
lines.append("")

# ---- 2. Business addresses ----
lines.append("-- 2. Business addresses")
addr_i = 0
for bid, addr_list in ADDRESSES.items():
    for a in addr_list:
        addr_i += 1
        lines.append(
            f"INSERT INTO public.business_addresses (id, business_id, label, street, city, postal_code, country, region, phone, email, is_primary, created_at, updated_at) "
            f"VALUES ('{uid(f'addr_{addr_i}')}', '{uid(bid)}', {sql_str(a['label'])}, {sql_str(a['street'])}, {sql_str(a['city'])}, {sql_str(a['postal'])}, {sql_str(a['country'])}, {sql_str(a['region'])}, {sql_str(a['phone'])}, {sql_str(a['email'])}, {sql_str(a['is_primary'])}, '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 3. Business policies ----
lines.append("-- 3. Business policies")
for bid, p in POLICIES.items():
    lines.append(
        f"INSERT INTO public.business_policies (business_id, timezone, booking_horizon_days, min_notice_minutes, cancellation_window_minutes, buffer_minutes, no_show_policy, return_window_days, refund_window_days, allow_reschedule, updated_at) "
        f"VALUES ('{uid(bid)}', {sql_str(p['timezone'])}, {p['horizon']}, {p['min_notice']}, {p['cancel']}, {p['buffer']}, {sql_str(p['no_show'])}, {p['ret']}, {p['ref']}, {sql_str(p['resched'])}, '2026-01-05T09:00:00+00:00') "
        f"ON CONFLICT DO NOTHING;"
    )
lines.append("")

# ---- 4. Delivery regions ----
lines.append("-- 4. Delivery regions")
dr_i = 0
for bid, regions in DELIVERY_REGIONS.items():
    for r in regions:
        dr_i += 1
        lines.append(
            f"INSERT INTO public.delivery_regions (id, business_id, name, cities, countries, delivery_fee_centimes, free_shipping_threshold_centimes, eta_min_hours, eta_max_hours, is_active, created_at, updated_at) "
            f"VALUES ('{uid(f'dr_{dr_i}')}', '{uid(bid)}', {sql_str(r['name'])}, {sql_arr(r['cities'])}, {sql_arr(r['countries'])}, {r['fee']}, {r['free']}, {r['min']}, {r['max']}, {sql_str(r['active'])}, '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 5. Staff memberships ----
lines.append("-- 5. Staff memberships (references auth.users placeholder UUIDs)")
staff_counter = 0
membership_ids = {}  # (bid, email) -> membership id
for bid, members in STAFF.items():
    for email, role in members:
        staff_counter += 1
        mid = uid(f"staff_{staff_counter}")
        membership_ids[(bid, email)] = mid
        lines.append(
            f"INSERT INTO public.memberships (id, business_id, user_id, role, status, joined_at, created_at, updated_at) "
            f"VALUES ('{mid}', '{uid(bid)}', '{uid(email)}', '{role}', 'active', '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 6. Products ----
lines.append("-- 6. Products")
prod_counter = 0
product_ids = {}  # (bid, name, occurrence_index) -> id
for bid, plist in PRODUCTS.items():
    occurrence = {}
    for (name, category, sku, price, cur, archived, desc) in plist:
        prod_counter += 1
        occurrence[name] = occurrence.get(name, 0) + 1
        pid = uid(f"prod_{prod_counter}")
        product_ids[(bid, name, occurrence[name])] = pid
        lines.append(
            f"INSERT INTO public.products (id, business_id, name, description, sku, base_price_centimes, currency, is_available, is_archived, created_at, updated_at) "
            f"VALUES ('{pid}', '{uid(bid)}', {sql_str(name)}, {sql_str(desc)}, {sql_str(sku)}, {price}, {sql_str(cur)}, {sql_str(not archived)}, {sql_str(archived)}, '2026-01-10T10:00:00+00:00', '2026-01-10T10:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 7. Product variants ----
lines.append("-- 7. Product variants (stock_quantity = inventory; some = 0 out-of-stock edge case)")
var_counter = 0
# Build product lookup: (bid, name) -> list of (occurrence, pid, price)
prod_lookup = {}
for (bid, name, occ), pid in product_ids.items():
    prod_lookup.setdefault((bid, name), []).append((occ, pid))
# Find price from PRODUCTS
product_price = {}
for bid, plist in PRODUCTS.items():
    for (name, category, sku, price, cur, archived, desc) in plist:
        product_price[(bid, name)] = price

for bid, pmap in VARIANTS.items():
    for pname, variants in pmap.items():
        matches = prod_lookup.get((bid, pname), [])
        price = product_price.get((bid, pname), 0)
        for (occ, pid) in matches:
            # consume variants in order per product occurrence
            pass
        # assign variants to each matching product occurrence round-robin
        vi = 0
        for (occ, pid) in matches:
            for (vname, override, stock, available) in variants:
                if vi >= len(variants):
                    break
                var_counter += 1
                vi += 1
                final_price = override if override is not None else price
                sku = f"{pname.split()[0][:3].upper()}-{vname.upper()}"
                lines.append(
                    f"INSERT INTO public.product_variants (id, business_id, product_id, sku, size, color, price_override_centimes, stock_quantity, is_available, created_at, updated_at) "
                    f"VALUES ('{uid(f'var_{var_counter}')}', '{uid(bid)}', '{pid}', {sql_str(sku)}, {sql_str(vname)}, NULL, {sql_str(final_price)}, {stock}, {sql_str(available)}, '2026-01-10T10:00:00+00:00', '2026-01-10T10:00:00+00:00') "
                    f"ON CONFLICT DO NOTHING;"
                )
lines.append("")

# ---- 8. Services ----
lines.append("-- 8. Services")
serv_counter = 0
service_ids = {}  # (bid, name) -> id
for bid, slist in SERVICES.items():
    for (name, cat, dur, price, desc) in slist:
        serv_counter += 1
        sid = uid(f"svc_{serv_counter}")
        service_ids[(bid, name)] = sid
        lines.append(
            f"INSERT INTO public.services (id, business_id, name, description, category, duration_minutes, price_centimes, currency, is_active, created_at, updated_at) "
            f"VALUES ('{sid}', '{uid(bid)}', {sql_str(name)}, {sql_str(desc)}, {sql_str(cat)}, {dur}, {price}, {sql_str(BUSINESSES[bid][3])}, true, '2026-01-15T09:00:00+00:00', '2026-01-15T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 9. Service variants ----
lines.append("-- 9. Service variants")
sv_counter = 0
for bid, svmap in SERVICE_VARIANTS.items():
    for sname, variants in svmap.items():
        sid = service_ids.get((bid, sname))
        if not sid:
            continue
        for (vname, odur, oprice) in variants:
            sv_counter += 1
            dur = odur if odur is not None else "NULL"
            price = oprice if oprice is not None else "NULL"
            lines.append(
                f"INSERT INTO public.service_variants (id, business_id, service_id, name, duration_minutes, price_centimes, currency, is_active, created_at, updated_at) "
                f"VALUES ('{uid(f'sv_{sv_counter}')}', '{uid(bid)}', '{sid}', {sql_str(vname)}, {dur}, {price}, {sql_str(BUSINESSES[bid][3])}, true, '2026-01-15T09:00:00+00:00', '2026-01-15T09:00:00+00:00') "
                f"ON CONFLICT DO NOTHING;"
            )
lines.append("")

# ---- 10. Staff services ----
lines.append("-- 10. Staff services (who performs what)")
for bid, svc_assign in SERVICE_STAFF.items():
    for sname, staff_emails in svc_assign.items():
        sid = service_ids.get((bid, sname))
        if not sid:
            continue
        for semail in staff_emails:
            mid = membership_ids.get((bid, semail))
            if mid is None:
                continue
            lines.append(
                f"INSERT INTO public.staff_services (business_id, user_id, service_id, is_primary, created_at) "
                f"VALUES ('{uid(bid)}', '{uid(semail)}', '{sid}', true, '2026-01-15T09:00:00+00:00') "
                f"ON CONFLICT DO NOTHING;"
            )
lines.append("")

# ---- 11. Availability rules ----
lines.append("-- 11. Availability rules (weekly hours)")
ar_counter = 0
for bid, rules in AVAILABILITY.items():
    for (wd, st, en) in rules:
        ar_counter += 1
        lines.append(
            f"INSERT INTO public.availability_rules (id, business_id, user_id, weekday, starts_at, ends_at, is_active, created_at, updated_at) "
            f"VALUES ('{uid(f'ar_{ar_counter}')}', '{uid(bid)}', NULL, {wd}, {sql_str(st)}, {sql_str(en)}, true, '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 12. Availability exceptions ----
lines.append("-- 12. Availability exceptions (closures, early close)")
ae_counter = 0
for bid, ex_list in EXCEPTIONS.items():
    for (d, closed, st, en, reason) in ex_list:
        ae_counter += 1
        lines.append(
            f"INSERT INTO public.availability_exceptions (id, business_id, user_id, exception_date, is_closed, starts_at, ends_at, reason, created_at) "
            f"VALUES ('{uid(f'ae_{ae_counter}')}', '{uid(bid)}', NULL, {sql_str(d)}, {sql_str(closed)}, {sql_str(st)}, {sql_str(en)}, {sql_str(reason)}, '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 13. Customers ----
lines.append("-- 13. Customers (fictional; edge cases: missing email/phone, missing consent)")
cust_counter = 0
customer_ids = {}  # (bid, idx) -> id
for bid, clist in CUSTOMERS.items():
    for idx, c in enumerate(clist, start=1):
        cust_counter += 1
        cid = uid(f"cust_{bid}_{idx}")
        customer_ids[(bid, idx)] = cid
        consent_ts = "'2026-01-05T09:00:00+00:00'" if c["consent"] else "NULL"
        lines.append(
            f"INSERT INTO public.customers (id, business_id, name, phone_e164, email, city, preferred_language, marketing_consent, consent_updated_at, notes, created_at, updated_at) "
            f"VALUES ('{cid}', '{uid(bid)}', {sql_str(c['name'])}, {sql_str(c['phone'])}, {sql_str(c['email'])}, {sql_str(c['city'])}, {sql_str(c['lang'])}, {sql_str(c['consent'])}, {consent_ts}, {sql_str('Cliente fictive (sample)')}, '2026-01-05T09:00:00+00:00', '2026-01-05T09:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 14. Orders ----
lines.append("-- 14. Orders (fictional; various statuses)")
order_counter = 0
for bid, clist in CUSTOMERS.items():
    for j in range(min(len(clist), 3)):
        order_counter += 1
        oid = uid(f"ord_{bid}_{j+1}")
        cust_idx = j + 1
        status = ["delivered", "confirmed", "cancelled"][j % 3]
        total = 45000 + (j * 15000)
        subtotal = total - 5000
        lines.append(
            f"INSERT INTO public.orders (id, business_id, customer_id, status, currency, subtotal_centimes, delivery_fee_centimes, discount_centimes, total_centimes, payment_method, delivery_address, delivery_city, notes, idempotency_key, created_at, updated_at) "
            f"VALUES ('{oid}', '{uid(bid)}', '{customer_ids[(bid, cust_idx)]}', '{status}', {sql_str(BUSINESSES[bid][3])}, {subtotal}, 5000, 0, {total}, 'cash_on_delivery', {sql_str('Adresse fictive (sample)')}, {sql_str(clist[j]['city'])}, {sql_str('Commande fictive (sample)')}, 'ord-sample-{bid}-{j+1}', '2026-02-0{j+1}T10:00:00+00:00', '2026-02-0{j+1}T10:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 15. Appointments ----
lines.append("-- 15. Appointments (fictional; edge cases: cancelled, no_show, conflict)")
# Appointment definitions: (business, customer_idx, service_name, staff_email, starts_at_iso, status, source, note)
APPOINTMENTS = [
    ("biz_mar_salon", 1, "Coupe femme", "staff.mar.salon.1@test.test", "2026-12-10T10:00:00+01:00", "completed", "manual", "Fictional sample appointment"),
    ("biz_mar_salon", 2, "Manucure gel", "staff.mar.salon.2@test.test", "2026-12-11T14:30:00+01:00", "confirmed", "whatsapp", "Fictional sample appointment"),
    ("biz_mar_salon", 3, "Soin visage éclat", "staff.mar.salon.1@test.test", "2026-12-12T11:00:00+01:00", "cancelled", "web", "Fictional sample: cancelled by customer"),
    ("biz_mar_salon", 1, "Épilation sourcils", "staff.mar.salon.2@test.test", "2026-12-15T09:00:00+01:00", "no_show", "manual", "Fictional sample: no-show"),
    ("biz_fra_rest", 1, "Privatisation salle", "staff.fra.rest.1@test.test", "2026-12-20T19:30:00+01:00", "confirmed", "manual", "Fictional sample: private dinner"),
    ("biz_fra_hotel", 1, "Massage en chambre", "staff.fra.hotel.2@test.test", "2026-12-15T16:00:00+01:00", "scheduled", "web", "Fictional sample: upcoming massage"),
    ("biz_fra_hotel", 2, "Chambre avec petit-déjeuner", "staff.fra.hotel.1@test.test", "2026-12-18T15:00:00+01:00", "scheduled", "web", "Fictional sample: upcoming stay"),
    ("biz_usa_clean", 1, "Nettoyage 2 pièces", "staff.usa.clean.1@test.test", "2026-12-05T09:00:00-05:00", "completed", "ai_assistant", "Fictional sample: cleaning done"),
    ("biz_usa_clean", 2, "Nettoyage maison entière", "staff.usa.clean.1@test.test", "2026-12-08T10:00:00-05:00", "cancelled", "manual", "Fictional sample: cancelled"),
    # Conflict edge case: same staff, overlapping time with appt 1 (10:00-10:45). This one starts 10:15 — excluded by gist constraint.
    ("biz_mar_salon", 2, "Coupe femme", "staff.mar.salon.1@test.test", "2026-12-10T10:15:00+01:00", "scheduled", "web", "Fictional sample: CONFLICT — overlaps existing appointment"),
]
appt_counter = 0
service_price = {}
for bid, slist in SERVICES.items():
    for (name, cat, dur, price, desc) in slist:
        service_price[(bid, name)] = (dur, price)

for (bid, cust_idx, sname, semail, starts_at, status, source, note) in APPOINTMENTS:
    if sname is None:
        continue
    appt_counter += 1
    aid = uid(f"appt_{appt_counter}")
    sid = service_ids.get((bid, sname))
    staff_uid = uid(semail)
    cid = customer_ids[(bid, cust_idx)]
    dur, price = service_price.get((bid, sname), (60, 18000))
    dt = datetime.fromisoformat(starts_at)
    ends_at = (dt + timedelta(minutes=dur)).isoformat()
    lines.append(
        f"INSERT INTO public.appointments (id, business_id, customer_id, service_id, assigned_user_id, status, starts_at, ends_at, duration_minutes, price_centimes, currency, source, notes, idempotency_key, created_at, updated_at) "
        f"VALUES ('{aid}', '{uid(bid)}', '{cid}', '{sid}', '{staff_uid}', '{status}', {sql_str(starts_at)}, {sql_str(ends_at)}, {dur}, {price}, {sql_str(BUSINESSES[bid][3])}, '{source}', {sql_str(note)}, 'appt-sample-{appt_counter}', '2026-01-15T09:00:00+00:00', '2026-01-15T09:00:00+00:00') "
        f"ON CONFLICT DO NOTHING;"
    )
lines.append("")

# ---- 16. Appointment status history ----
lines.append("-- 16. Appointment status history")
hist_counter = 0
appt_index = 0
for (bid, cust_idx, sname, semail, starts_at, status, source, note) in APPOINTMENTS:
    if sname is None:
        continue
    appt_index += 1
    aid = uid(f"appt_{appt_index}")
    hist_counter += 1
    lines.append(
        f"INSERT INTO public.appointment_status_history (id, business_id, appointment_id, from_status, to_status, reason, changed_by, created_at) "
        f"VALUES ('{uid(f'hist_{hist_counter}')}', '{uid(bid)}', '{aid}', NULL, '{status}', {sql_str(source)}, '{uid(semail)}', '2026-01-15T09:00:00+00:00') "
        f"ON CONFLICT DO NOTHING;"
    )
lines.append("")

# ---- 17. Customer channel identities ----
lines.append("-- 17. Customer channel identities (WhatsApp links for conversations)")
channel_counter = 0
channel_identity_ids = {}  # (bid, cust_idx) -> id
for bid, clist in CUSTOMERS.items():
    for idx, c in enumerate(clist, start=1):
        channel_counter += 1
        chid = uid(f"chid_{bid}_{idx}")
        channel_identity_ids[(bid, idx)] = chid
        phone = c.get("phone")
        name = c.get("name")
        email = c.get("email")
        # external_customer_id is NOT NULL; WhatsApp external ID is normally the
        # phone, but fall back to email, then a deterministic placeholder, when
        # the customer has no phone (so the row still satisfies NOT NULL + UNIQUE).
        if phone:
            external_id = phone
        elif email:
            external_id = email
        else:
            external_id = f"no-contact-{cid}"
        lines.append(
            f"INSERT INTO public.customer_channel_identities (id, business_id, customer_id, channel_type, external_customer_id, external_customer_name, created_at, updated_at) "
            f"VALUES ('{chid}', '{uid(bid)}', '{customer_ids[(bid, idx)]}', 'whatsapp', {sql_str(external_id)}, {sql_str(name)}, '2026-03-01T10:00:00+00:00', '2026-03-01T10:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 18. Conversations ----
lines.append("-- 18. Conversations (one per customer with channel identity)")
conv_counter = 0
conversation_ids = {}  # (bid, cust_idx) -> id
conversation_statuses = ["open", "open", "resolved", "open", "open", "resolved", "open"]
for bid, clist in CUSTOMERS.items():
    for idx, c in enumerate(clist, start=1):
        conv_counter += 1
        covid = uid(f"conv_{bid}_{idx}")
        conversation_ids[(bid, idx)] = covid
        chid = channel_identity_ids.get((bid, idx))
        status = conversation_statuses[(idx - 1) % len(conversation_statuses)]
        # assigned_to is nullable and the testing schema has no users table, so we
        # deliberately leave it NULL. (Some deployments add a users FK; a fake
        # staff UUID would violate it.) Set to NULL rather than a non-existent user.
        assigned_to = "NULL"
        lines.append(
            f"INSERT INTO public.conversations (id, business_id, customer_id, channel_identity_id, channel_type, external_conversation_id, status, assigned_to, ai_paused, last_message_at, metadata, created_at, updated_at) "
            f"VALUES ('{covid}', '{uid(bid)}', '{customer_ids[(bid, idx)]}', '{chid}', 'whatsapp', {sql_str(f'sample.wa.{bid[-1]}.{idx:02d}')}, '{status}', {assigned_to}, false, '2026-12-01T12:00:00+00:00', {sql_str('{"sample": true}')}, '2026-11-20T10:00:00+00:00', '2026-12-01T12:00:00+00:00') "
            f"ON CONFLICT DO NOTHING;"
        )
lines.append("")

# ---- 19. Messages ----
lines.append("-- 19. Messages (sample WhatsApp conversation threads)")
msg_counter = 0
for bid, clist in CUSTOMERS.items():
    for idx, c in enumerate(clist, start=1):
        covid = conversation_ids.get((bid, idx))
        if not covid:
            continue
        customer_name = c.get("name", "Customer")
        # 6 messages per conversation: inbound, ai, inbound, ai, inbound, staff
        messages = [
            ("inbound", "customer", f"Bonjour, je veux commander ce produit. Il est disponible ?", "received", None, None),
            ("outbound", "ai", f"Bonjour {customer_name.split()[0]} ! Oui, il est en stock. La livraison est de 20 MAD, gratuite dès 500 MAD, paiement à la livraison.", "read", "2026-12-01T11:00:00+00:00", None),
            ("inbound", "customer", "Parfait. Je confirme la commande, merci.", "received", None, None),
            ("outbound", "ai", f"Commande enregistrée (brouillon) : Produit exemple. Un membre de l'équipe va vous confirmer par WhatsApp.", "read", "2026-12-01T11:00:00+00:00", None),
            ("inbound", "customer", "Merci ! À très vite.", "received", None, None),
            ("outbound", "staff", "Merci pour votre confiance, nous préparons votre commande avec soin.", "read", "2026-12-01T11:00:00+00:00", STAFF[bid][0][0] if STAFF.get(bid) else None),
        ]
        base_time = datetime.fromisoformat("2026-12-01T10:00:00+00:00")
        for i, (direction, sender_type, body, status, read_at, staff_email) in enumerate(messages):
            msg_counter += 1
            mid = uid(f"msg_{msg_counter}")
            channel_type = "whatsapp"
            external_msg_id = f"sample.wamid.{bid[-1]}{idx:02d}{i+1:02d}"
            # sent_by is nullable and the testing schema has no users table, so leave it
            # NULL rather than a fake staff UUID (would violate any users FK).
            sent_by = "NULL"
            created_at = (base_time + timedelta(minutes=i*7)).isoformat()
            lines.append(
                f"INSERT INTO public.messages (id, business_id, conversation_id, channel_type, direction, sender_type, body, message_type, media_url, external_message_id, status, read_at, sent_by, metadata, created_at, updated_at) "
                f"VALUES ('{mid}', '{uid(bid)}', '{covid}', '{channel_type}', '{direction}', '{sender_type}', {sql_str(body)}, 'text', NULL, {sql_str(external_msg_id)}, '{status}', {sql_str(read_at)}, {sent_by}, {sql_str('{"sample": true}')}, {sql_str(created_at)}, {sql_str(created_at)}) "
                f"ON CONFLICT DO NOTHING;"
            )
lines.append("")

lines.append("-- =====================================================================")
lines.append("-- Seed complete. Run testdbstuff/tests/verify.sql to confirm counts.")
lines.append("-- =====================================================================")

with open("db/seed.sql", "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
