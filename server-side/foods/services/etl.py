from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
import time
import requests
import gzip
import json
import os
import tempfile
import re
from django.db import transaction
from django.db.models import Count, Q
from django.conf import settings
from foods.models import Food

NUTRITION_FIELDS = (
    "kcal_per_100",
    "protein_g",
    "carbs_g",
    "sugars_g",
    "fat_g",
    "saturated_fat_g",
    "fibers_g",
    "salt_g",
)

TRACKED_FIELDS = ("name", "ean", "unit", *NUTRITION_FIELDS)

DEFAULT_OFF_SEARCH_URL = "https://cz.openfoodfacts.org/api/v2/search"
DEFAULT_OFF_DUMP_URL = "https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz"

LIQUID_UNITS = {"ml", "cl", "dl", "l", "fl oz", "fl. oz", "fl.oz"}
SOLID_UNITS = {"g", "kg", "mg", "oz", "lb"}

QUANTITY_LIQUID_RE = re.compile(r"(?:^|[\s\d.,x×])(ml|cl|dl|l)\b", re.IGNORECASE)
QUANTITY_SOLID_RE = re.compile(r"(?:^|[\s\d.,x×])(mg|g|kg)\b", re.IGNORECASE)

BEVERAGE_EXACT_CATEGORIES = frozenset({
    "en:beverages",
    "en:waters",
    "en:spring-waters",
    "en:mineral-waters",
    "en:milks",
    "en:plant-milks",
    "en:soy-milks",
    "en:oat-milks",
    "en:juices",
    "en:fruit-juices",
    "en:juices-and-nectars",
    "en:nectars",
    "en:sodas",
    "en:colas",
    "en:beers",
    "en:wines",
    "en:teas",
    "en:iced-teas",
    "en:coffees",
    "en:energy-drinks",
    "en:smoothies",
    "en:syrups",
    "cs:napoje",
    "cs:vody",
    "cs:mleka",
    "cs:dzusy",
    "cs:piva",
    "cs:vina",
})

KJ_TO_KCAL = Decimal("4.184")
MAX_KCAL = Decimal("9999.99")
MAX_KJ = Decimal("41840.00")

_UNIT_SUFFIX_RE = re.compile(r"\s*(kcal|kj|g|mg)\s*$", re.IGNORECASE)


def _parse_decimal(value, *, max_val: Decimal, default: Decimal | None = None) -> Decimal | None:
    if value is None or value == "":
        return default

    cleaned = _UNIT_SUFFIX_RE.sub("", str(value)).replace(",", ".").replace(" ", "").strip()
    if not cleaned:
        return default

    try:
        dec = Decimal(cleaned).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    except (InvalidOperation, ValueError):
        return default

    if dec < Decimal("0.00") or dec > max_val:
        return None
    return dec


def _get_nutrient_raw(nutriments: dict, base_key: str):
    """Vrátí první dostupnou hodnotu živiny z OFF (100g -> value -> holý klíč)."""
    for key in (f"{base_key}_100g", f"{base_key}_value", base_key):
        val = nutriments.get(key)
        if val is not None and val != "":
            return val
    return None


def _parse_optional_nutrient(nutriments: dict, base_key: str) -> Decimal:
    """Vrátí hodnotu živiny v g/100g, nebo 0.00 pokud chybí či je mimo rozsah."""
    raw_val = _get_nutrient_raw(nutriments, base_key)
    parsed = _parse_decimal(raw_val, max_val=Decimal("100.00"), default=Decimal("0.00"))
    return parsed if parsed is not None else Decimal("0.00")


def _kj_to_kcal(kj_val: Decimal) -> Decimal | None:
    kcal = (kj_val / KJ_TO_KCAL).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    return kcal if kcal <= MAX_KCAL else None


def _parse_energy_field(raw_val, unit_raw, *, default_unit: str) -> Decimal | None:
    """Převede hodnotu energetického pole na kcal podle uvedené nebo výchozí jednotky."""
    if raw_val is None or raw_val == "":
        return None

    unit = str(unit_raw or default_unit).strip().lower()
    if unit == "kcal":
        return _parse_decimal(raw_val, max_val=MAX_KCAL)

    kj = _parse_decimal(raw_val, max_val=MAX_KJ)
    if kj is None:
        return None
    return _kj_to_kcal(kj)


def _extract_energy_kcal(
    nutriments: dict,
    *,
    protein_g: Decimal,
    carbs_g: Decimal,
    fat_g: Decimal,
) -> Decimal | None:
    """
    Vícekrokové získání energetické hodnoty na 100 g/ml:
    1. Přímá kcal pole (energy-kcal_100g, energy-kcal_value, energy-kcal)
    2. Přepočet z kJ polí (energy-kj_100g, energy-kj_value, energy-kj)
    3. Obecná pole (energy_100g, energy_value, energy) dle energy_unit
    4. Záložní výpočet z makroživin (4*P + 4*S + 9*T)
    """
    kcal_candidates = (
        ("energy-kcal_100g", nutriments.get("energy-kcal_unit")),
        ("energy-kcal_value", nutriments.get("energy-kcal_unit")),
        ("energy-kcal", nutriments.get("energy-kcal_unit")),
    )
    kj_candidates = (
        ("energy-kj_100g", nutriments.get("energy-kj_unit")),
        ("energy-kj_value", nutriments.get("energy-kj_unit")),
        ("energy-kj", nutriments.get("energy-kj_unit")),
        ("energy_100g", nutriments.get("energy_unit")),
        ("energy_value", nutriments.get("energy_unit")),
        ("energy", nutriments.get("energy_unit")),
    )

    kcal: Decimal | None = None
    for key, unit in kcal_candidates:
        parsed = _parse_energy_field(nutriments.get(key), unit, default_unit="kcal")
        if parsed is not None:
            kcal = parsed
            break

    # Pokud je kcal None nebo podezřelá 0.00, zkusíme najít kladnou hodnotu v kJ/energy polích
    if kcal is None or kcal == Decimal("0.00"):
        for key, unit in kj_candidates:
            parsed = _parse_energy_field(nutriments.get(key), unit, default_unit="kj")
            if parsed is not None and (kcal is None or parsed > Decimal("0.00")):
                kcal = parsed
                break

    if kcal is not None:
        return kcal

    # Fallback: dopočet z makroživin (Atwaterův vzorec)
    macro_sum = protein_g + carbs_g + fat_g
    if Decimal("0.00") < macro_sum <= Decimal("100.00"):
        estimated = (
            protein_g * Decimal("4")
            + carbs_g * Decimal("4")
            + fat_g * Decimal("9")
        ).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        if estimated <= MAX_KCAL:
            return estimated

    return None

def detect_unit(raw: dict) -> str:
    """Determines whether nutritional values per 100 are in 'ml' (liquids) or 'g' (solids)."""
    qty_unit = str(raw.get("product_quantity_unit") or raw.get("quantity_unit") or "").strip().lower()
    if qty_unit in LIQUID_UNITS:
        return Food.UNIT_ML
    if qty_unit in SOLID_UNITS:
        return Food.UNIT_G

    quantity_str = str(raw.get("quantity") or "").strip()
    if quantity_str:
        if QUANTITY_LIQUID_RE.search(quantity_str):
            return Food.UNIT_ML
        if QUANTITY_SOLID_RE.search(quantity_str):
            return Food.UNIT_G

    for tag in raw.get("categories_tags") or []:
        if str(tag).strip().lower() in BEVERAGE_EXACT_CATEGORIES:
            return Food.UNIT_ML

    return Food.UNIT_G

def normalize_openfoodfacts_item(raw: dict) -> dict | None:
    """
    Cleans a single record from OpenFoodFacts.
    Required: valid EAN (8/13 digits), name, and energy value
    (direct kcal, converted from kJ, or estimated from macronutrients).
    """
    ean = str(raw.get("code") or raw.get("ean") or "").strip()
    if len(ean) == 14 and ean.startswith("0"):
        ean = ean[1:]

    name = str(
        raw.get("product_name_cs")
        or raw.get("product_name")
        or raw.get("product_name_sk")
        or raw.get("product_name_en")
        or raw.get("generic_name_cs")
        or ""
    ).strip()

    if not ean.isdigit() or len(ean) not in (8, 13) or not name:
        return None

    nutriments = raw.get("nutriments") or {}

    # Makroživiny parsujeme před energií, aby je bylo možné použít pro fallback dopočet
    sugars = _parse_optional_nutrient(nutriments, "sugars")
    protein = _parse_optional_nutrient(nutriments, "proteins")
    carbs = _parse_optional_nutrient(nutriments, "carbohydrates")
    fat = _parse_optional_nutrient(nutriments, "fat")
    saturated_fat = _parse_optional_nutrient(nutriments, "saturated-fat")
    fibers = _parse_optional_nutrient(nutriments, "fiber")
    salt = _parse_optional_nutrient(nutriments, "salt")

    kcal = _extract_energy_kcal(
        nutriments,
        protein_g=protein,
        carbs_g=carbs,
        fat_g=fat,
    )
    if kcal is None:
        return None

    image_url = str(raw.get("image_front_small_url") or raw.get("image_url") or "").strip()

    return {
        "ean": ean,
        "name": name[:255],
        "unit": detect_unit(raw),
        "kcal_per_100": kcal,
        "protein_g": protein,
        "carbs_g": carbs,
        "sugars_g": sugars,
        "fat_g": fat,
        "saturated_fat_g": saturated_fat,
        "fibers_g": fibers,
        "salt_g": salt,
        "image_path": image_url[:255],
    }


def fetch_products_from_api(page: int = 1, page_size: int = 100, max_retries: int = 3) -> list[dict]:
    """Fetches one page of data from OpenFoodFacts API v2."""
    source_url = getattr(settings, "FOOD_ETL_SOURCE_URL", DEFAULT_OFF_SEARCH_URL)
    params = {
        "page": page,
        "page_size": page_size,
        "sort_by": "last_modified_t",
        "fields": "code,product_name,product_name_cs,product_name_sk,product_name_en,"
            "generic_name_cs,ingredients_text_cs,quantity,product_quantity_unit,"
            "categories_tags,countries_tags,countries,lang,lc,nutriments,"
            "image_front_small_url,image_url",
    }
    headers = {
        "User-Agent": "KalorickaKalkulacka-StudentProject/1.0 (contact: lukas.zvonicek.s01@osu.cz)",
        "Accept": "application/json",
    }

    last_exception = None
    for attempt in range(1, max_retries + 1):
        try:
            response = requests.get(source_url, params=params, timeout=(5, 12), headers=headers)
            if response.status_code in (429, 502, 503, 504) and attempt < max_retries:
                time.sleep(1.5 * attempt)
                continue
            response.raise_for_status()
            payload = response.json()

            if isinstance(payload, list):
                return payload
            if isinstance(payload, dict) and isinstance(payload.get("products"), list):
                return payload["products"]
            raise ValueError("Neočekávaný formát odpovědi z externího API.")
        except requests.RequestException as exc:
            last_exception = exc
            if attempt < max_retries:
                time.sleep(1.5 * attempt)
                continue
            raise

    raise last_exception

def _process_batch(raw_products: list[dict], existing_by_ean: dict[str, Food], stats: dict[str, int]) -> None:
    """Cleans and saves a single batch of products within a single database transaction."""
    with transaction.atomic():
        for raw in raw_products:
            cleaned = normalize_openfoodfacts_item(raw)
            if cleaned is None:
                stats["invalid"] += 1
                continue

            ean = cleaned["ean"]
            existing = existing_by_ean.get(ean)

            if existing is None:
                food = Food(**cleaned, is_active=True, source=Food.SOURCE_OFF_API)
                food.save()
                existing_by_ean[ean] = food
                stats["created"] += 1
            else:
                if existing.is_locked:
                    stats["skipped"] += 1
                    continue
                
                has_changes = any(
                    getattr(existing, field) != cleaned[field]
                    for field in TRACKED_FIELDS
                )
                for field in TRACKED_FIELDS:
                    setattr(existing, field, cleaned[field])

                if not existing.image_path and cleaned["image_path"]:
                    existing.image_path = cleaned["image_path"]
                    has_changes = True

                if has_changes:
                    existing.save()
                    stats["updated"] += 1
                else:
                    stats["skipped"] += 1


def run_food_etl(max_pages: int = 3, page_delay: float = 1.5) -> dict[str, int]:
    """
    Fetches the most recently added and updated foods from OFF API (delta sync).
    Default limit of 3 pages (300 items) ensures fast execution without HTTP timeout in admin.
    """
    stats = {"created": 0, "updated": 0, "skipped": 0, "invalid": 0}
    existing_by_ean = {
        food.ean: food
        for food in Food.objects.filter(is_active=True).exclude(ean="")
    }

    for page in range(1, max_pages + 1):
        try:
            raw_products = fetch_products_from_api(page=page, page_size=100)
        except requests.RequestException:
            # If at least page 1 has completed and OFF API temporarily returns 503,
            # keep saved data from previous pages and finish without crashing.
            if page > 1:
                break
            raise

        if not raw_products:
            break

        prev_changes = stats["created"] + stats["updated"]
        _process_batch(raw_products, existing_by_ean, stats)
        new_changes = (stats["created"] + stats["updated"]) - prev_changes

        if new_changes == 0:
            break

        if page < max_pages and page_delay > 0:
            time.sleep(page_delay)

    return stats

def run_full_food_etl(
    start_page: int = 1,
    max_pages: int | None = None,
    on_progress=None,
) -> dict[str, int]:
    """Complete initial import of all valid Czech products across all API pages."""
    stats = {"created": 0, "updated": 0, "skipped": 0, "invalid": 0}
    existing_by_ean = {
        food.ean: food
        for food in Food.objects.filter(is_active=True).exclude(ean="")
    }

    page = start_page
    processed_pages = 0
    consecutive_errors = 0

    while True:
        if max_pages is not None and processed_pages >= max_pages:
            break

        try:
            raw_products = fetch_products_from_api(page=page, page_size=100)
            consecutive_errors = 0
        except requests.RequestException:
            consecutive_errors += 1
            if consecutive_errors >= 5:
                raise
            time.sleep(60)
            continue

        if not raw_products:
            break

        _process_batch(raw_products, existing_by_ean, stats)
        processed_pages += 1

        if on_progress:
            on_progress(page, stats)

        page += 1
        time.sleep(7.0)

    return stats

CZECH_COUNTRY_TAGS = {
    "en:czech-republic",
    "en:czechia",
    "cs:cesko",
    "cs:ceska-republika",
    "sk:cesko",
    "sk:ceska-republika",
    "de:tschechien",
    "fr:republique-tcheque",}

CZECH_COUNTRY_SUFFIXES = (
    ":czech-republic",
    ":czechia",
    ":cesko",
    ":ceska-republika",
)

# Znaky ř, ů, ě se nevyskytují ve slovenštině ani polštině – spolehlivě identifikují český text
CZECH_SPECIFIC_CHARS = frozenset("řůěŘŮĚ")

# Rychlý řetězcový předfiltr pro hrubé vyřazení ~98 % zahraničních řádků před json.loads()
DUMP_PREFILTER_TOKENS = (
    "czech",
    "cesk",
    "česk",
    "česko",
    "\\u010desk",
    "\\u010cesk",
    "\\u0158",
    "\\u0159",
    "\\u016e",
    "\\u016f",
    "\\u011a",
    "\\u011b",
    "tschechien",
    "republique-tcheque",
    "product_name_cs",
    "generic_name_cs",
    "ingredients_text_cs",
    '"lang":"cs"',
    '"lang": "cs"',
    '"lc":"cs"',
    '"lc": "cs"',
    "859",
)

def _line_might_be_czech(line: str) -> bool:
    """Fast pre-check before JSON parsing so valid Czech records are never dropped early."""
    lowered = line.lower()
    if any(token in lowered for token in DUMP_PREFILTER_TOKENS):
        return True
    return any(ch in line for ch in CZECH_SPECIFIC_CHARS)


def is_czech_product(raw: dict) -> bool:
    """Returns True if the product is sold in CZ or has a Czech name/EAN."""
    # 1. Tagy zemí (countries_tags i countries_hierarchy)
    for field in ("countries_tags", "countries_hierarchy"):
        for tag in raw.get(field) or []:
            tag_lower = str(tag).strip().lower()
            if tag_lower in CZECH_COUNTRY_TAGS or tag_lower.endswith(CZECH_COUNTRY_SUFFIXES):
                return True

    # 2. Volný text v poli countries
    countries_text = str(raw.get("countries") or "").lower()
    if any(kw in countries_text for kw in ("czech", "česko", "cesko", "česká", "ceska")):
        return True

    # 3. Lokalizovaná česká pole
    if any(
        str(raw.get(f) or "").strip()
        for f in ("product_name_cs", "generic_name_cs", "ingredients_text_cs")
    ):
        return True

    # 4. Jazyk záznamu nastavený na češtinu
    if str(raw.get("lang") or "").strip().lower() == "cs":
        return True
    if str(raw.get("lc") or "").strip().lower() == "cs":
        return True

    # 5. Specificky česká diakritika (ř, ů, ě) v názvu produktu
    primary_name = str(raw.get("product_name") or raw.get("generic_name") or "")
    if any(ch in primary_name for ch in CZECH_SPECIFIC_CHARS):
        return True

    # 6. Český EAN prefix 859 (včetně 14místného GTIN-14 s úvodní nulou)
    code = str(raw.get("code") or raw.get("ean") or "").strip()
    if len(code) == 14 and code.startswith("0"):
        code = code[1:]
    return code.startswith("859")


def download_off_dump(dest_path: str, url: str = DEFAULT_OFF_DUMP_URL, on_download_progress=None) -> str:
    """Downloads the current bulk .jsonl.gz export from Open Food Facts to disk."""
    headers = {
        "User-Agent": "KalorickaKalkulacka-StudentProject/1.0 (contact@example.com)",
    }
    with requests.get(url, stream=True, timeout=(10, 60), headers=headers) as response:
        response.raise_for_status()
        total_bytes = int(response.headers.get("Content-Length", 0))
        downloaded = 0
        last_reported_mb = 0

        with open(dest_path, "wb") as f:
            for chunk in response.iter_content(chunk_size=1024 * 1024):
                if chunk:
                    f.write(chunk)
                    downloaded += len(chunk)
                    current_mb = downloaded // (100 * 1024 * 1024)
                    if on_download_progress and current_mb > last_reported_mb:
                        last_reported_mb = current_mb
                        on_download_progress(downloaded, total_bytes)
    return dest_path


def run_dump_food_etl(
    file_path: str | None = None,
    keep_file: bool = False,
    on_progress=None,
    on_download_progress=None,
) -> dict[str, int]:
    """
    Loads a local or automatically downloaded .jsonl.gz export from OpenFoodFacts
    and saves valid Czech foods to the database.
    """
    temp_file_created = False
    if not file_path:
        fd, temp_path = tempfile.mkstemp(prefix="off_dump_", suffix=".jsonl.gz")
        os.close(fd)
        file_path = download_off_dump(temp_path, on_download_progress=on_download_progress)
        temp_file_created = True

    stats = {"created": 0, "updated": 0, "skipped": 0, "invalid": 0}
    existing_by_ean = {
        food.ean: food
        for food in Food.objects.filter(is_active=True).exclude(ean="")
    }

    batch = []
    batch_num = 0

    try:
        with gzip.open(file_path, "rt", encoding="utf-8") as f:
            for line in f:
                if not _line_might_be_czech(line):
                    continue

                line = line.strip()
                if not line:
                    continue

                try:
                    raw = json.loads(line)
                except json.JSONDecodeError:
                    stats["invalid"] += 1
                    continue

                if not isinstance(raw, dict) or not is_czech_product(raw):
                    continue

                batch.append(raw)
                if len(batch) >= 500:
                    _process_batch(batch, existing_by_ean, stats)
                    batch.clear()
                    batch_num += 1
                    if on_progress:
                        on_progress(batch_num, stats)

        if batch:
            _process_batch(batch, existing_by_ean, stats)
            batch.clear()
            batch_num += 1
            if on_progress:
                on_progress(batch_num, stats)
    finally:
        if temp_file_created and not keep_file and os.path.exists(file_path):
            os.remove(file_path)

    return stats


def verify_food_database_quality() -> dict[str, int]:
    """Checks data integrity in the database (duplicate EANs, missing required fields)."""
    active = Food.objects.filter(is_active=True)
    duplicate_eans = (
        active.exclude(ean="")
        .values("ean")
        .annotate(c=Count("id"))
        .filter(c__gt=1)
        .count()
    )
    bad_ean_count = sum(
        1 for ean in active.values_list("ean", flat=True)
        if not ean or not ean.isdigit() or len(ean) not in (8, 13)
    )
    missing_required = active.filter(
        Q(name__isnull=True) | Q(name="") |
        Q(kcal_per_100__isnull=True) | Q(kcal_per_100__lt=0) | Q(kcal_per_100__gt=9999.99)
    ).count()

    return {
        "total_active": active.count(),
        "duplicate_eans": duplicate_eans,
        "invalid_eans": bad_ean_count,
        "missing_required_fields": missing_required,
    }