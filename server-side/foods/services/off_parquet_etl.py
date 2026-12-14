from __future__ import annotations

import re
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from pathlib import Path
from typing import Any

import duckdb
from django.db import transaction

from foods.models import Food

TWO_PLACES = Decimal("0.01")
KJ_TO_KCAL = Decimal("4.184")
SODIUM_G_TO_SALT_G = Decimal("2.5")
EAN_RE = re.compile(r"^\d{8,14}$")


@dataclass
class OffParquetImportStats:
    scanned: int = 0
    created: int = 0
    updated: int = 0
    unchanged: int = 0
    discarded: int = 0


def _to_decimal(val: Any) -> Decimal | None:
    if val is None or isinstance(val, bool):
        return None
    try:
        d = Decimal(str(val))
    except (InvalidOperation, ValueError):
        return None
    if d.is_nan() or d.is_infinite() or d < 0:
        return None
    return d.quantize(TWO_PLACES, rounding=ROUND_HALF_UP)


def _clean_text(val: Any) -> str:
    if val is None:
        return ""
    return " ".join(str(val).replace("\xa0", " ").strip().split())


def _infer_unit(quantity: Any) -> str:
    if not quantity:
        return Food.UNIT_G
    q = str(quantity).strip().lower()
    if re.search(r"\b\d+(?:[.,]\d+)?\s*(?:ml|cl|dl|l)\b", q):
        return Food.UNIT_ML
    return Food.UNIT_G


def _build_duckdb_query(limit: int | None = None) -> str:
    limit_clause = f"LIMIT {int(limit)}" if limit and limit > 0 else ""
    return f"""
    WITH filtered AS (
        SELECT
            trim(code) AS code,
            quantity,
            list_extract(list_filter(product_name, lambda x: x.lang = 'cs' AND trim(x.text) <> ''), 1).text AS name_cs,
            list_extract(list_filter(product_name, lambda x: x.lang = 'sk' AND trim(x.text) <> ''), 1).text AS name_sk,
            list_extract(list_filter(product_name, lambda x: x.lang = 'main' AND trim(x.text) <> ''), 1).text AS name_main,
            list_extract(list_filter(nutriments, lambda x: x.name = 'energy-kcal'), 1)."100g" AS kcal_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'energy-kj'), 1)."100g" AS kj_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'proteins'), 1)."100g" AS proteins_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'carbohydrates'), 1)."100g" AS carbs_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'sugars'), 1)."100g" AS sugars_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'fat'), 1)."100g" AS fat_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'saturated-fat'), 1)."100g" AS sat_fat_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'fiber'), 1)."100g" AS fiber_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'salt'), 1)."100g" AS salt_100g,
            list_extract(list_filter(nutriments, lambda x: x.name = 'sodium'), 1)."100g" AS sodium_100g
        FROM read_parquet(?)
        WHERE
            code IS NOT NULL
            AND (obsolete IS NULL OR obsolete = FALSE)
            AND (
                list_contains(countries_tags, 'en:czech-republic')
                OR list_contains(countries_tags, 'en:slovakia')
                OR starts_with(trim(code), '859')
                OR len(list_filter(product_name, lambda x: x.lang = 'cs' AND trim(x.text) <> '')) > 0
            )
    )
    SELECT
        code,
        COALESCE(NULLIF(trim(name_cs), ''), NULLIF(trim(name_sk), ''), NULLIF(trim(name_main), '')) AS resolved_name,
        quantity,
        kcal_100g,
        kj_100g,
        proteins_100g,
        carbs_100g,
        sugars_100g,
        fat_100g,
        sat_fat_100g,
        fiber_100g,
        salt_100g,
        sodium_100g
    FROM filtered
    WHERE
        COALESCE(NULLIF(trim(name_cs), ''), NULLIF(trim(name_sk), ''), NULLIF(trim(name_main), '')) IS NOT NULL
        AND proteins_100g IS NOT NULL
        AND carbs_100g IS NOT NULL
        AND fat_100g IS NOT NULL
    {limit_clause}
    """


def normalize_off_parquet_row(row: tuple[Any, ...]) -> dict[str, Any] | None:
    (
        raw_code,
        raw_name,
        quantity,
        kcal_raw,
        kj_raw,
        prot_raw,
        carbs_raw,
        sugars_raw,
        fat_raw,
        sat_fat_raw,
        fiber_raw,
        salt_raw,
        sodium_raw,
    ) = row

    ean = _clean_text(raw_code)
    if not EAN_RE.match(ean):
        return None
    if len(ean) == 14 and ean.startswith("0"):
        ean = ean[1:]
    if len(ean) > 13:
        return None

    name = _clean_text(raw_name)[:255]
    if len(name) < 2:
        return None

    protein = _to_decimal(prot_raw)
    carbs = _to_decimal(carbs_raw)
    fat = _to_decimal(fat_raw)
    if protein is None or carbs is None or fat is None:
        return None

    kcal = _to_decimal(kcal_raw)
    if kcal is None:
        kj = _to_decimal(kj_raw)
        if kj is not None:
            kcal = (kj / KJ_TO_KCAL).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)
    if kcal is None:
        if protein > 0 and carbs > 0 and fat > 0:
            kcal = (protein * Decimal("4") + carbs * Decimal("4") + fat * Decimal("9")).quantize(
                TWO_PLACES, rounding=ROUND_HALF_UP
            )

    if kcal is None or kcal <= 0:
        return None

    if kcal > Decimal("950") or protein > Decimal("100") or carbs > Decimal("100") or fat > Decimal("100"):
        return None

    sugars = _to_decimal(sugars_raw) or Decimal("0.00")
    sat_fat = _to_decimal(sat_fat_raw) or Decimal("0.00")
    fiber = _to_decimal(fiber_raw) or Decimal("0.00")

    salt = _to_decimal(salt_raw)
    if salt is None:
        sodium_g = _to_decimal(sodium_raw)
        if sodium_g is not None:
            salt = (sodium_g * SODIUM_G_TO_SALT_G).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)
    if salt is None:
        salt = Decimal("0.00")

    return {
        "ean": ean,
        "name": name,
        "unit": _infer_unit(quantity),
        "kcal_per_100": kcal,
        "protein_g": protein,
        "carbs_g": carbs,
        "sugars_g": sugars,
        "fat_g": fat,
        "saturated_fat_g": sat_fat,
        "fibers_g": fiber,
        "salt_g": salt,
        "is_active": True,
        "source": Food.SOURCE_OFF_PARQUET,
    }


def import_off_parquet(
    parquet_path: str | Path,
    *,
    dry_run: bool = False,
    limit: int | None = None,
    chunk_size: int = 1000,
) -> OffParquetImportStats:
    path = Path(parquet_path)
    if not path.exists() or not path.is_file():
        raise FileNotFoundError(f"Parquet soubor nebyl nalezen: {path}")

    stats = OffParquetImportStats()
    model_fields = {f.name for f in Food._meta.get_fields()}
    updatable_fields = [
        f
        for f in (
            "name",
            "unit",
            "kcal_per_100",
            "protein_g",
            "carbs_g",
            "sugars_g",
            "fat_g",
            "saturated_fat_g",
            "fibers_g",
            "salt_g",
            "is_active",
        )
        if f in model_fields
    ]

    con = duckdb.connect(database=":memory:")
    try:
        cursor = con.execute(_build_duckdb_query(limit=limit), [str(path)])

        while True:
            raw_batch = cursor.fetchmany(chunk_size)
            if not raw_batch:
                break

            stats.scanned += len(raw_batch)
            deduped_batch: dict[str, dict[str, Any]] = {}
            for raw_row in raw_batch:
                normalized = normalize_off_parquet_row(raw_row)
                if normalized is None:
                    stats.discarded += 1
                    continue
                payload = {k: v for k, v in normalized.items() if k in model_fields}
                deduped_batch[payload["ean"]] = payload

            if not deduped_batch:
                continue

            existing_by_ean = {
                food.ean: food
                for food in Food.objects.filter(ean__in=deduped_batch.keys())
            }

            to_create: list[Food] = []
            to_update: list[Food] = []

            for ean, payload in deduped_batch.items():
                existing = existing_by_ean.get(ean)
                if existing is None:
                    to_create.append(Food(**payload))
                    stats.created += 1
                    continue
                else:
                    # Pokud položku ručně upravil/uzamkl admin, import na ni nesahá
                    if existing.is_locked:
                        stats.unchanged += 1
                        continue

                changed = False
                for field_name in updatable_fields:
                    new_val = payload[field_name]
                    if getattr(existing, field_name) != new_val:
                        setattr(existing, field_name, new_val)
                        changed = True

                if changed:
                    to_update.append(existing)
                    stats.updated += 1
                else:
                    stats.unchanged += 1

            if not dry_run:
                with transaction.atomic():
                    if to_create:
                        Food.objects.bulk_create(to_create, batch_size=chunk_size)
                    if to_update:
                        Food.objects.bulk_update(to_update, fields=updatable_fields, batch_size=chunk_size)
    finally:
        con.close()

    return stats