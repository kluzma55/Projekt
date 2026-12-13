import csv
import io
import json
import re
import unicodedata
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from pathlib import Path
from typing import Any

from django.db import transaction

from foods.models import Food

TWO_PLACES = Decimal("0.01")
KJ_TO_KCAL = Decimal("4.184")
SODIUM_MG_TO_SALT_G = Decimal("0.0025")  # 1 mg Na = 2.5 mg NaCl = 0.0025 g soli


@dataclass
class BaseFoodImportStats:
    created: int = 0
    updated: int = 0
    unchanged: int = 0
    discarded: int = 0


def normalize_base_food_name(raw_name: Any) -> str:
    """Normalizuje název suroviny (Unicode NFC, ořezání a sloučení mezer)."""
    if raw_name is None:
        return ""
    cleaned = unicodedata.normalize("NFC", str(raw_name)).replace("\xa0", " ")
    return " ".join(cleaned.strip().split())


def _parse_decimal(value: Any) -> Decimal | None:
    """Převede číslo (včetně české desetinné čárky a 'stopa'/'tr') na Decimal."""
    if value is None or isinstance(value, bool):
        return None
    if isinstance(value, Decimal):
        val = value
    elif isinstance(value, (int, float)):
        val = Decimal(str(value))
    else:
        raw = str(value).strip().lower()
        if not raw or raw in {"-", "–", "—", "n/a", "na", "null", "none"}:
            return None
        if raw in {"tr", "trace", "stopa", "stopy"}:
            return Decimal("0.00")
        raw = raw.replace(",", ".")
        match = re.search(r"-?\d+(?:\.\d+)?", raw)
        if not match:
            return None
        try:
            val = Decimal(match.group(0))
        except InvalidOperation:
            return None

    if val.is_nan() or val.is_infinite() or val < 0:
        return None
    return val.quantize(TWO_PLACES, rounding=ROUND_HALF_UP)


def _first_present(row: dict[str, Any], keys: tuple[str, ...]) -> Any:
    """Vrátí první neprázdnou hodnotu podle seznamu možných klíčů (case-insensitive)."""
    lowered = {str(k).strip().lower(): v for k, v in row.items() if k is not None}
    for key in keys:
        val = lowered.get(key.lower())
        if val is not None and str(val).strip() != "":
            return val
    return None


def _normalize_unit(raw_unit: Any) -> str:
    if raw_unit is None:
        return Food.UNIT_G
    unit = str(raw_unit).strip().lower()
    if unit in {"ml", "l", "milliliter", "millilitre"}:
        return Food.UNIT_ML
    return Food.UNIT_G


def normalize_base_food_row(raw: dict[str, Any]) -> dict[str, Any] | None:
    """
    Validuje a normalizuje jeden záznam základní suroviny z JSON nebo CSV (vč. NutriDatabaze.cz).
    """
    raw_name = _first_present(
        raw,
        (
            "name",
            "nazev",
            "název",
            "origfdnm",
            "origfoodname",
            "název potraviny v češtině",
            "název potraviny",
            "nazev potraviny",
            "food_name",
        ),
    )
    name = normalize_base_food_name(raw_name)
    if len(name) < 2:
        return None

    protein = _parse_decimal(
        _first_present(
            raw,
            ("protein_per_100", "protein", "bilkoviny", "bílkoviny", "bílkoviny [g]", "prot [g]", "prot"),
        )
    )
    carbs = _parse_decimal(
        _first_present(
            raw,
            (
                "carbs_per_100",
                "carbs",
                "sacharidy",
                "sacharidy celkové [g]",
                "sacharidy celkove [g]",
                "cho [g]",
                "cho",
            ),
        )
    )
    if carbs is None:
        carbs = _parse_decimal(_first_present(raw, ("chot [g]", "chot")))

    fat = _parse_decimal(
        _first_present(
            raw,
            ("fat_per_100", "fat", "tuky", "tuky celkové [g]", "tuky celkove [g]", "fat [g]", "fat_total"),
        )
    )
    if protein is None or carbs is None or fat is None:
        return None

    kcal = _parse_decimal(
        _first_present(raw, ("kcal_per_100", "kcal", "energy_kcal", "energie [kcal]", "enerc [kcal]", "enercc", "enerc"))
    )
    if kcal is None:
        kj = _parse_decimal(_first_present(raw, ("kj_per_100", "kj", "energy_kj", "energie [kj]", "enerc [kj]")))
        if kj is not None:
            kcal = (kj / KJ_TO_KCAL).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)
    if kcal is None:
        kcal = (
            protein * Decimal("4") + carbs * Decimal("4") + fat * Decimal("9")
        ).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)

    if kcal > Decimal("950") or protein > Decimal("100") or carbs > Decimal("100") or fat > Decimal("100"):
        return None

    fiber = _parse_decimal(
        _first_present(
            raw,
            ("fibers_g", "fiber_per_100", "fiber", "vlaknina", "vláknina", "vláknina celková [g]", "fibt [g]", "fibt"),
        )
    )
    sugar = _parse_decimal(
        _first_present(
            raw,
            ("sugars_g", "sugar_per_100", "sugars_per_100", "sugar", "cukry", "cukry celkové [g]", "sugar [g]"),
        )
    )
    saturated_fat = _parse_decimal(
        _first_present(
            raw,
            (
                "saturated_fat_g",
                "saturated_fat_per_100",
                "saturated_fat",
                "nasycene_mastne_kyseliny",
                "nasycené mastné kyseliny [g]",
                "fasat [g]",
                "fasat",
            ),
        )
    )
    salt = _parse_decimal(
        _first_present(raw, ("salt_g", "salt_per_100", "salt", "sul", "sůl", "sůl [g]", "nacl [g]", "nacl"))
    )
    if salt is None:
        sodium_mg = _parse_decimal(_first_present(raw, ("sodium_mg", "sodik", "sodík", "na [mg]", "na")))
        if sodium_mg is not None:
            salt = (sodium_mg * SODIUM_MG_TO_SALT_G).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)
    
    unit = _normalize_unit(_first_present(raw, ("unit", "jednotka", "mj")))

    return {
        "ean": "",
        "name": name,
        "unit": unit,
        "kcal_per_100": kcal,
        "protein_g": protein,
        "carbs_g": carbs,
        "sugars_g": sugar,
        "fat_g": fat,
        "saturated_fat_g": saturated_fat,
        "fibers_g": fiber,
        "salt_g": salt,
        "is_active": True,
        "source": Food.SOURCE_BASE_FOODS,
    }


def load_base_food_rows(file_path: str | Path) -> list[dict[str, Any]]:
    """Načte seznam surových záznamů ze souboru .json nebo .csv."""
    path = Path(file_path)
    if not path.exists() or not path.is_file():
        raise FileNotFoundError(f"Soubor nebyl nalezen: {path}")

    suffix = path.suffix.lower()
    if suffix == ".json":
        content = path.read_text(encoding="utf-8-sig")
        data = json.loads(content)
        if isinstance(data, dict) and "items" in data:
            data = data["items"]
        if not isinstance(data, list):
            raise ValueError("JSON soubor musí obsahovat pole objektů nebo klíč 'items'.")
        return [row for row in data if isinstance(row, dict)]

    if suffix in {".csv", ".tsv"}:
        raw_bytes = path.read_bytes()
        text = None
        for encoding in ("utf-8-sig", "cp1250", "latin-1"):
            try:
                text = raw_bytes.decode(encoding)
                break
            except UnicodeDecodeError:
                continue
        if text is None:
            raise ValueError(f"Nepodařilo se dekódovat soubor {path} (podporováno UTF-8 a CP1250).")

        sample = text[:4096]
        delimiter = "\t" if suffix == ".tsv" else (";" if sample.count(";") >= sample.count(",") else ",")
        reader = csv.DictReader(io.StringIO(text), delimiter=delimiter)
        parsed_rows: list[dict[str, Any]] = []
        for row in reader:
            cleaned = {
                (k.strip() if k is not None else ""): (v.strip() if isinstance(v, str) else v)
                for k, v in row.items()
            }
            if any(v not in (None, "") for v in cleaned.values()):
                parsed_rows.append(cleaned)
        return parsed_rows

    raise ValueError(f"Nepodporovaný formát souboru '{suffix}'. Použijte .json nebo .csv.")


@transaction.atomic
def import_base_foods_from_rows(
    raw_rows: list[dict[str, Any]],
    *,
    dry_run: bool = False,
) -> BaseFoodImportStats:
    """
    Idempotentní import základních surovin bez EAN (ean='').
    Páruje existující záznamy podle normalizovaného názvu (case-insensitive) + ean=''.
    """
    stats = BaseFoodImportStats()
    model_fields = {f.name for f in Food._meta.get_fields()}

    # Načteme existující položky bez EAN do paměti (řeší i Unicode casefold v SQLite a eliminuje N+1 dotazy)
    existing_by_key: dict[str, Food] = {}
    for food in Food.objects.filter(ean="").order_by("id"):
        key = normalize_base_food_name(food.name).casefold()
        if key and key not in existing_by_key:
            existing_by_key[key] = food

    deduped_payloads: dict[str, dict[str, Any]] = {}
    for raw in raw_rows:
        normalized = normalize_base_food_row(raw)
        if normalized is None:
            stats.discarded += 1
            continue
        payload = {k: v for k, v in normalized.items() if k in model_fields}
        lookup_key = payload["name"].casefold()
        deduped_payloads[lookup_key] = payload

    for lookup_key, payload in deduped_payloads.items():
        existing = existing_by_key.get(lookup_key)

        if existing is None:
            stats.created += 1
            create_payload = dict(payload)
            for optional_decimal in ("fibers_g", "sugars_g", "saturated_fat_g", "salt_g"):
                if optional_decimal in model_fields and create_payload.get(optional_decimal) is None:
                    create_payload[optional_decimal] = Decimal("0.00")
            if not dry_run:
                created_food = Food.objects.create(**create_payload)
                existing_by_key[lookup_key] = created_food
            else:
                existing_by_key[lookup_key] = Food(**create_payload)
            continue

        if existing.is_locked:
            stats.unchanged += 1
            continue
        
        changed_fields: list[str] = []
        for field_name, new_val in payload.items():
            if field_name in {"ean", "source"}:
                continue
            # Nepřepisujeme existující volitelné mikroživiny hodnotou None, pokud je nový zdroj nemá
            if new_val is None and field_name in {"fibers_g", "sugars_g", "saturated_fat_g", "salt_g"}:
                continue
            old_val = getattr(existing, field_name)
            if old_val != new_val:
                setattr(existing, field_name, new_val)
                changed_fields.append(field_name)

        if changed_fields:
            stats.updated += 1
            if not dry_run:
                existing.save(update_fields=changed_fields)
        else:
            stats.unchanged += 1

    if dry_run:
        transaction.set_rollback(True)

    return stats