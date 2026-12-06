"""App Store listing and screenshots for Nurse & Nap.

Paths are relative to this file. No passwords or phone numbers here: the review
contact is read from ~/.appstoreconnect/review_contact.json.

Raw screenshots come from the simulator with invented demo data: build Debug and launch with
`-screenshotDemo` (see App/Debug/DemoData.swift). raw/<device>/<lang>/ holds one folder per
app language; nb-NO raws are used for the "no" store locale.
"""

BUNDLE_ID = "com.nandodavis.nursenap"
APP_NAME = "Nurse & Nap"
ICON = "../App/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
PRIMARY_LOCALE = "en-US"

# ---------------------------------------------------------------- web pages
SUPPORT_URL = "https://apps.nandodavis.com/nursenap"
MARKETING_URL = "https://apps.nandodavis.com/nursenap"
PRIVACY_URL = "https://apps.nandodavis.com/nursenap/privacy.html"

# ---------------------------------------------------------------- fields
CATEGORIES = {"primaryCategory": "LIFESTYLE", "secondaryCategory": "HEALTH_AND_FITNESS"}
COPYRIGHT = "2026 Nando Davis"
CONTENT_RIGHTS = "DOES_NOT_USE_THIRD_PARTY_CONTENT"
RELEASE_TYPE = "AFTER_APPROVAL"
PRICE = {"territory": "NOR", "amount": "50.0"}   # 50 kr base; Apple derives other countries
AVAILABILITY = {"exclude": [], "new_territories": True}
# Confirmed by the user on 6 Dec 2026: health or wellness topics yes, everything else none / no.
_BOOL_NO = ["advertising", "ageAssurance", "gambling", "lootBox", "messagingAndChat", "parentalControls",
            "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess", "userGeneratedContent",
            "datingAndRelationships", "sharedLocation"]
_LEVEL_NONE = ["alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
               "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation",
               "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity",
               "violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic"]
AGE_RATING = {**{k: False for k in _BOOL_NO}, **{k: "NONE" for k in _LEVEL_NONE}, "healthOrWellnessTopics": True}
REVIEW = {
    "demoAccountRequired": False,
    "notes": (
        "Nurse & Nap is a baby log for parents: breastfeeding (per side), bottles, pumping, sleep, diapers, "
        "growth, medicine, temperature and notes.\n\n"
        "No account or login. On first launch, enter any baby name and birth date. Then:\n"
        "- Today tab: tap Left or Right to start a breastfeed timer (switch, pause, stop); Sleep starts a sleep "
        "timer; Wet / Dirty / Both log a diaper; + on any card opens the full editor.\n"
        "- While a timer runs, a Live Activity with controls shows on the Lock Screen and in the Dynamic Island.\n"
        "- History tab: per-day summary and entries. Trends tab: charts over 7/14/30 days.\n"
        "- Settings: add babies, units, night theme, CSV and PDF export, and Share with partner.\n"
        "- Widgets: Feeding, Sleep, Diaper and Today (add from the Home Screen).\n\n"
        "Data is stored on the device and synced through the user's own private iCloud database (CloudKit). "
        "Share with partner uses standard iCloud sharing (UICloudSharingController); testing it needs a second "
        "Apple Account, but everything else works with one device and without signing in to iCloud.\n\n"
        "The attached video (iPhone simulator, 2 min) starts on the Home Screen: launch, first-run setup, a breastfeed with "
        "switch, pause and stop from the Dynamic Island, a diaper and a bottle, then History, Trends and Settings.\n\n"
        "No permissions are requested (iOS may ask once to allow Live Activities). The app registers for remote notifications only to receive silent "
        "CloudKit change pushes; it shows no notifications. No third-party SDKs, analytics or ads. "
        "No in-app purchases."
    ),
}
REVIEW_ATTACHMENTS = ["review/app-review.mp4"]

# Features the app does NOT have; check fails if a listing mentions them.
NOT_IN_APP = ["Siri", "Apple Watch", "reminder", "Health app", "HealthKit", "Android"]

# ---------------------------------------------------------------- screenshots
OUT_DIR = "marketing"
TARGETS = {
    "iphone-69": (1320, 2868, "phone"),
    "iphone-63": (1206, 2622, "phone"),
    "ipad-13": (2064, 2752, "tablet"),
}
SCREENSHOT_SETS = {
    "APP_IPHONE_67": "marketing/{locale}/iphone-69",
    "APP_IPHONE_61": "marketing/{locale}/iphone-63",
    "APP_IPAD_PRO_3GEN_129": "marketing/{locale}/ipad-13",
}
PREVIEWS = {}
PREVIEW_POSTER = "00:00:05:00"
SHOT_LOCALES = ["nl-NL", "de-DE", "es-ES", "no"]
RAW_LANG = {"en-US": "en-US", "nl-NL": "nl-NL", "de-DE": "de-DE", "es-ES": "es-ES", "no": "nb-NO"}

THEME = dict(
    font='-apple-system, "SF Pro Rounded", "SF Pro Display", "Helvetica Neue", sans-serif',
    text="#1C1B1F", sub="#5F5C63", accent="#D9584C", glow_alpha="38",
    background="linear-gradient(180deg, #FBE3DC 0%, #F6F3EF 55%, #F6F3EF 100%)",
    chip_bg="#FFFFFFCC", chip_border="#EBDDD5",
    frame="linear-gradient(145deg,#2B3036,#0E1114 40%,#22272C)", frame_rim="#4A5058", shadow="#5A281E40",
    island=True,              # the raws have the island painted out; draw it on every iPhone frame
)


def _slide(id, raw, shows, captions, hero=False):
    """captions: {locale: (title, sub[, chips])}; raws per language from raw/<device>/<lang>/<raw>.png."""
    def shots(loc):
        lang = RAW_LANG[loc]
        return dict(phone=f"raw/iphone/{lang}/{raw}.png", tablet=f"raw/ipad/{lang}/{raw}.png")

    def text(loc):
        c = captions[loc]
        d = dict(title=c[0], sub=c[1])
        if len(c) > 2:
            d["chips"] = c[2]
        return d

    s = dict(id=id, hero=hero, shows=shows, **shots(PRIMARY_LOCALE), **text(PRIMARY_LOCALE))
    s["i18n"] = {loc: {**text(loc), **shots(loc)} for loc in SHOT_LOCALES}
    return s


SLIDES = [
    _slide("today", "01-today", hero=True,
           shows="Today screen: breastfeed running on the left for 7 min with Switch/Pause/Stop; bottle, pumping, "
                 "awake time and last diaper cards",
           captions={
               "en-US": ("Log feeds\n[in one tap.]", "Breast, bottle, sleep and diapers, with the next side remembered"),
               "nl-NL": ("Voedingen\n[in één tik.]", "Borst, fles, slaap en luiers, en welke kant de volgende is"),
               "de-DE": ("Stillen mit\n[einem Tipp.]", "Brust, Fläschchen, Schlaf und Windeln – die nächste Seite merkt sich die App"),
               "es-ES": ("Registra tomas\n[con un toque.]", "Pecho, biberón, sueño y pañales, y qué pecho toca después"),
               "no": ("Logg amming\n[med ett trykk.]", "Bryst, flaske, søvn og bleier – appen husker neste side"),
           }),
    _slide("share", "06-settings",
           shows="Settings: babies, Share with partner (Share Mila), units, night mode, CSV and PDF export",
           captions={
               "en-US": ("Share with\n[your partner.]", "You both log the same baby, each on your own phone, through iCloud"),
               "nl-NL": ("Deel met\n[je partner.]", "Jullie houden samen één baby bij, ieder op de eigen telefoon, via iCloud"),
               "de-DE": ("Mit dem Partner\n[teilen.]", "Ihr protokolliert dasselbe Baby, jeder auf seinem iPhone, über iCloud"),
               "es-ES": ("Comparte con\n[tu pareja.]", "Registráis al mismo bebé, cada uno en su móvil, a través de iCloud"),
               "no": ("Del med\n[partneren.]", "Dere logger samme baby, hver på sin telefon, via iCloud"),
           }),
    _slide("trends", "02-trends",
           shows="Trends over 14 days: feeds per day (breast and bottle), sleep hours per day, diapers per day",
           captions={
               "en-US": ("See the\n[pattern.]", "Feeds, sleep and diapers over 7, 14 or 30 days"),
               "nl-NL": ("Zie het\n[ritme.]", "Voedingen, slaap en luiers over 7, 14 of 30 dagen"),
               "de-DE": ("Den Rhythmus\n[erkennen.]", "Mahlzeiten, Schlaf und Windeln über 7, 14 oder 30 Tage"),
               "es-ES": ("Descubre\n[su ritmo.]", "Tomas, sueño y pañales en 7, 14 o 30 días"),
               "no": ("Se\n[rytmen.]", "Måltider, søvn og bleier over 7, 14 eller 30 dager"),
           }),
    _slide("night", "04-night",
           shows="Today screen in the dim, warm night theme with the running feed",
           captions={
               "en-US": ("Easy on\n[tired eyes.]", "A dim, warm night theme for 3 a.m. feeds"),
               "nl-NL": ("Zacht voor\n[moeie ogen.]", "Een gedimd, warm nachtthema voor de voeding van 3 uur"),
               "de-DE": ("Sanft zu\n[müden Augen.]", "Ein gedimmtes, warmes Nachtdesign fürs Stillen um 3 Uhr"),
               "es-ES": ("Suave para\n[ojos cansados.]", "Un tema nocturno tenue y cálido para la toma de las 3"),
               "no": ("Skånsomt for\n[trøtte øyne.]", "Et dempet, varmt nattema for ammingen klokka tre"),
           }),
    _slide("history", "03-history",
           shows="History for today: summary (feeds, breast time, sleep, naps, diapers, pumped) and the list of entries",
           captions={
               "en-US": ("Every day\n[at a glance.]", "Totals and every entry, ready for the check-up"),
               "nl-NL": ("Elke dag\n[in één oogopslag.]", "Totalen en alle momenten, klaar voor het consultatiebureau"),
               "de-DE": ("Jeder Tag\n[auf einen Blick.]", "Summen und jeder Eintrag, bereit für die U-Untersuchung"),
               "es-ES": ("Cada día\n[de un vistazo.]", "Totales y cada registro, listos para la revisión"),
               "no": ("Hver dag\n[på et øyeblikk.]", "Summer og alle registreringer, klare til helsestasjonen"),
           }),
    _slide("editor", "05-editor",
           shows="Bottle editor sheet: time, amount in oz/ml, breast milk or formula, note",
           captions={
               "en-US": ("And everything\n[else, too.]", "Bottles, pumping, growth, medicine, temperature and notes"),
               "nl-NL": ("En al het\n[andere ook.]", "Flessen, kolven, groei, medicijnen, temperatuur en notities"),
               "de-DE": ("Und alles\n[andere auch.]", "Fläschchen, Abpumpen, Wachstum, Medikamente, Temperatur und Notizen"),
               "es-ES": ("Y todo\n[lo demás.]", "Biberones, extracción, crecimiento, medicinas, temperatura y notas"),
               "no": ("Og alt\n[det andre.]", "Flaske, pumping, vekst, medisiner, temperatur og notater"),
           }),
]

# ---------------------------------------------------------------- texts
_EN_DESC = """Nurse & Nap is a baby log for the first months: feeds, sleep and diapers in one tap each, shared with your partner, and easy on the eyes at night.

Start a breastfeed on the left or right, switch sides, pause and stop. Nurse & Nap remembers which side you ended on, so you know where to start next time. Wet, dirty or both is a single tap. Sleep runs as a timer, and naps and night sleep are told apart for you.

EVERYTHING IN ONE PLACE
• Breastfeeding per side, bottles (breast milk or formula) and pumping per side
• Sleep, diapers, growth (weight, length, head), medicine, temperature and notes
• Fix the time of any entry afterwards, or undo a quick log

SHARE WITH YOUR PARTNER
Invite the other parent through iCloud. You both log and see the same baby, each on your own phone and Apple Account. No Nurse & Nap account, no sign-up.

SEE THE DAY AND THE PATTERN
• Today: time since the last feed, time awake and the last diaper
• History: a summary of each day and every entry
• Trends: feeds, sleep, diapers, bottle volume and weight over 7, 14 or 30 days
• Doctor report as PDF, or all entries as a CSV spreadsheet

MADE FOR THE NIGHT SHIFT
• A dim, warm night theme turns on automatically in the evening
• Live Activity on the Lock Screen and in the Dynamic Island, with buttons to switch sides, pause and stop
• Home Screen widgets to start a feed, log a diaper or see today's totals

ALSO
• More than one baby
• Metric or imperial units
• iPhone and iPad, in English, Dutch, German, Spanish and Norwegian

PRIVATE BY DESIGN
Your log stays on your devices and in your own iCloud. No ads, no analytics, no tracking, no subscription.

Nurse & Nap records what you enter. It doesn't give medical advice; if you're worried about your baby, contact your midwife or doctor."""

_NL_DESC = """Nurse & Nap is een babydagboek voor de eerste maanden: voedingen, slaap en luiers met één tik, gedeeld met je partner, en rustig voor je ogen 's nachts.

Start een borstvoeding links of rechts, wissel van kant, pauzeer en stop. Nurse & Nap onthoudt aan welke kant je eindigde, zodat je weet waar je de volgende keer begint. Nat, poep of allebei is één tik. Slaap loopt als timer, en dutjes en nachtslaap worden voor je uit elkaar gehouden.

ALLES OP ÉÉN PLEK
• Borstvoeding per kant, flessen (moedermelk of kunstvoeding) en kolven per kant
• Slaap, luiers, groei (gewicht, lengte, hoofdomtrek), medicijnen, temperatuur en notities
• Pas de tijd van elk moment later aan, of maak een snelle registratie ongedaan

DEEL MET JE PARTNER
Nodig de andere ouder uit via iCloud. Jullie zien en vullen dezelfde baby aan, ieder op de eigen telefoon en Apple Account. Geen Nurse & Nap-account, niet aanmelden.

ZIE DE DAG EN HET RITME
• Vandaag: tijd sinds de laatste voeding, hoe lang wakker en de laatste luier
• Geschiedenis: een samenvatting van elke dag en alle momenten
• Trends: voedingen, slaap, luiers, flesvolume en gewicht over 7, 14 of 30 dagen
• Rapport voor de arts als pdf, of alles als csv-spreadsheet

GEMAAKT VOOR DE NACHTDIENST
• Een gedimd, warm nachtthema gaat 's avonds vanzelf aan
• Live Activity op het toegangsscherm en in het Dynamic Island, met knoppen om te wisselen, te pauzeren en te stoppen
• Widgets op het beginscherm om een voeding te starten, een luier te noteren of de totalen van vandaag te zien

VERDER
• Meer dan één baby
• Metrisch of imperiaal
• iPhone en iPad, in het Nederlands, Engels, Duits, Spaans en Noors

PRIVÉ
Je gegevens blijven op je apparaten en in je eigen iCloud. Geen reclame, geen analytics, geen tracking, geen abonnement.

Nurse & Nap legt vast wat jij invult. Het geeft geen medisch advies; maak je je zorgen, neem dan contact op met je verloskundige, het consultatiebureau of je huisarts."""

_DE_DESC = """Nurse & Nap ist ein Babytagebuch für die ersten Monate: Stillen, Schlaf und Windeln mit einem Tipp, geteilt mit dem Partner und nachts angenehm für die Augen.

Starte das Stillen links oder rechts, wechsle die Seite, pausiere und stoppe. Nurse & Nap merkt sich, auf welcher Seite du aufgehört hast, damit du weißt, wo du das nächste Mal anfängst. Nass, Stuhl oder beides ist ein einziger Tipp. Schlaf läuft als Timer, Nickerchen und Nachtschlaf werden automatisch unterschieden.

ALLES AN EINEM ORT
• Stillen pro Seite, Fläschchen (Muttermilch oder Pre-Nahrung) und Abpumpen pro Seite
• Schlaf, Windeln, Wachstum (Gewicht, Größe, Kopfumfang), Medikamente, Temperatur und Notizen
• Die Zeit jedes Eintrags später korrigieren oder einen schnellen Eintrag rückgängig machen

MIT DEM PARTNER TEILEN
Lade den anderen Elternteil über iCloud ein. Ihr seht und ergänzt dasselbe Baby, jeder auf seinem eigenen iPhone und Apple Account. Kein Nurse-&-Nap-Konto, keine Registrierung.

DEN TAG UND DEN RHYTHMUS SEHEN
• Heute: Zeit seit der letzten Mahlzeit, Wachzeit und die letzte Windel
• Verlauf: eine Zusammenfassung jedes Tages und alle Einträge
• Trends: Mahlzeiten, Schlaf, Windeln, Fläschchenmenge und Gewicht über 7, 14 oder 30 Tage
• Bericht für den Arzt als PDF oder alle Einträge als CSV-Tabelle

GEMACHT FÜR DIE NACHTSCHICHT
• Ein gedimmtes, warmes Nachtdesign schaltet sich abends automatisch ein
• Live-Aktivität auf dem Sperrbildschirm und in der Dynamic Island, mit Tasten zum Wechseln, Pausieren und Stoppen
• Widgets auf dem Home-Bildschirm, um das Stillen zu starten, eine Windel einzutragen oder die heutigen Summen zu sehen

AUSSERDEM
• Mehrere Babys
• Metrische oder imperiale Einheiten
• iPhone und iPad, auf Deutsch, Englisch, Niederländisch, Spanisch und Norwegisch

PRIVAT
Deine Daten bleiben auf deinen Geräten und in deiner eigenen iCloud. Keine Werbung, keine Analyse, kein Tracking, kein Abo.

Nurse & Nap speichert, was du einträgst. Die App gibt keinen medizinischen Rat; wenn du dir Sorgen machst, wende dich an deine Hebamme oder deinen Kinderarzt."""

_ES_DESC = """Nurse & Nap es un diario del bebé para los primeros meses: tomas, sueño y pañales con un toque, compartido con tu pareja y suave para la vista de noche.

Empieza una toma en el pecho izquierdo o derecho, cambia de lado, pausa y para. Nurse & Nap recuerda en qué pecho terminaste, para que sepas por cuál empezar la próxima vez. Pis, caca o ambos es un solo toque. El sueño funciona como temporizador y distingue siestas y sueño nocturno por ti.

TODO EN UN SITIO
• Lactancia por pecho, biberones (leche materna o de fórmula) y extracción por pecho
• Sueño, pañales, crecimiento (peso, talla, perímetro craneal), medicinas, temperatura y notas
• Corrige la hora de cualquier registro después, o deshaz un registro rápido

COMPARTE CON TU PAREJA
Invita al otro progenitor a través de iCloud. Los dos veis y añadís al mismo bebé, cada uno en su móvil y con su Apple Account. Sin cuenta de Nurse & Nap ni registro.

VE EL DÍA Y SU RITMO
• Hoy: tiempo desde la última toma, tiempo despierto y el último pañal
• Historial: un resumen de cada día y todos los registros
• Tendencias: tomas, sueño, pañales, volumen de biberón y peso en 7, 14 o 30 días
• Informe para el pediatra en PDF, o todos los registros en una hoja CSV

PENSADO PARA LA NOCHE
• Un tema nocturno tenue y cálido se activa solo por la noche
• Actividad en directo en la pantalla bloqueada y en la Dynamic Island, con botones para cambiar de pecho, pausar y parar
• Widgets en la pantalla de inicio para empezar una toma, apuntar un pañal o ver los totales de hoy

ADEMÁS
• Más de un bebé
• Unidades métricas o imperiales
• iPhone y iPad, en español, inglés, neerlandés, alemán y noruego

PRIVADO
Tus datos se quedan en tus dispositivos y en tu propio iCloud. Sin anuncios, sin analíticas, sin seguimiento, sin suscripción.

Nurse & Nap guarda lo que tú apuntas. No da consejo médico; si te preocupa tu bebé, consulta con tu matrona o pediatra."""

_NO_DESC = """Nurse & Nap er en babydagbok for de første månedene: amming, søvn og bleier med ett trykk, delt med partneren og skånsom for øynene om natta.

Start ammingen på venstre eller høyre side, bytt side, sett på pause og stopp. Nurse & Nap husker hvilken side du sluttet på, så du vet hvor du skal begynne neste gang. Våt, bæsj eller begge er ett trykk. Søvn går som tidtaker, og lur og nattesøvn skilles automatisk.

ALT PÅ ETT STED
• Amming per side, flaske (morsmelk eller morsmelkerstatning) og pumping per side
• Søvn, bleier, vekst (vekt, lengde, hodeomkrets), medisiner, temperatur og notater
• Endre tidspunktet for en registrering i ettertid, eller angre en rask registrering

DEL MED PARTNEREN
Inviter den andre forelderen via iCloud. Dere ser og fyller inn samme baby, hver på sin telefon og Apple-konto. Ingen Nurse & Nap-konto, ingen registrering.

SE DAGEN OG RYTMEN
• I dag: tid siden siste måltid, hvor lenge våken og siste bleie
• Historikk: et sammendrag av hver dag og alle registreringer
• Trender: måltider, søvn, bleier, flaskemengde og vekt over 7, 14 eller 30 dager
• Rapport til legen som PDF, eller alt som CSV-regneark

LAGET FOR NATTEVAKTEN
• Et dempet, varmt nattema slår seg på av seg selv om kvelden
• Live-aktivitet på låseskjermen og i Dynamic Island, med knapper for å bytte side, pause og stoppe
• Widgeter på Hjem-skjermen for å starte amming, registrere en bleie eller se dagens summer

OGSÅ
• Flere babyer
• Metriske eller imperiske enheter
• iPhone og iPad, på norsk, engelsk, nederlandsk, tysk og spansk

PRIVAT
Dataene blir på enhetene dine og i din egen iCloud. Ingen reklame, ingen analyse, ingen sporing, ikke abonnement.

Nurse & Nap lagrer det du registrerer. Appen gir ikke medisinske råd; er du bekymret for babyen, kontakt jordmor, helsestasjonen eller legen."""

LOCALES = {
    "en-US": dict(name="Nurse & Nap: Baby Tracker", subtitle="Feeding, Sleep & Diaper Log",
                  keywords="breastfeeding,newborn,nursing,timer,pumping,bottle,infant,partner,share,growth,widget,mom,dad,twins",
                  promo="Log feeds, sleep and diapers in one tap, share the same log with your partner, and switch to the dim night theme for 3 a.m. feeds.",
                  description=_EN_DESC),
    "en-GB": dict(name="Nurse & Nap: Baby Tracker", subtitle="Feeding, Sleep & Nappy Log",
                  keywords="breastfeeding,newborn,nursing,timer,pumping,bottle,infant,partner,share,growth,widget,mum,dad,diaper",
                  promo="Log feeds, sleep and nappies in one tap, share the same log with your partner, and switch to the dim night theme for 3 a.m. feeds.",
                  description=_EN_DESC.replace("diapers", "nappies").replace("diaper", "nappy")
                  .replace("midwife or doctor", "midwife, health visitor or GP")),
    "nl-NL": dict(name="Nurse & Nap: Borstvoeding", subtitle="Baby slaap, luiers en flesjes",
                  keywords="tracker,voeding,kolven,zuigeling,pasgeboren,timer,partner,delen,groei,dagboek,kunstvoeding",
                  promo="Noteer voedingen, slaap en luiers met één tik, deel hetzelfde dagboek met je partner en gebruik het gedimde nachtthema voor de voeding van 3 uur.",
                  description=_NL_DESC),
    "de-DE": dict(name="Nurse & Nap: Stillprotokoll", subtitle="Baby Tracker: Schlaf & Windeln",
                  keywords="stillen,abpumpen,fläschchen,neugeborenes,säugling,timer,partner,teilen,wachstum,tagebuch,mama,papa",
                  promo="Stillen, Schlaf und Windeln mit einem Tipp eintragen, dasselbe Protokoll mit dem Partner teilen und nachts das gedimmte Nachtdesign nutzen.",
                  description=_DE_DESC),
    "es-ES": dict(name="Nurse & Nap: Lactancia Bebé", subtitle="Registro de sueño y pañales",
                  keywords="tomas,biberon,sacaleches,recien,nacido,pecho,temporizador,pareja,compartir,crecimiento,mama,papa",
                  promo="Apunta tomas, sueño y pañales con un toque, comparte el mismo registro con tu pareja y usa el tema nocturno tenue para la toma de las 3.",
                  description=_ES_DESC),
    "no": dict(name="Nurse & Nap: Ammedagbok", subtitle="Babysøvn, bleier og flaske",
               keywords="amming,pumping,nyfødt,spedbarn,måltid,tidtaker,partner,dele,vekst,mamma,pappa,tracker,baby",
               promo="Registrer amming, søvn og bleier med ett trykk, del samme dagbok med partneren og bruk det dempede nattemaet når du ammer klokka tre.",
               description=_NO_DESC),
}
