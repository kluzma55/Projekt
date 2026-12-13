import json
import tempfile
from decimal import Decimal
from pathlib import Path

from django.core.management import call_command
from django.test import TestCase

from foods.models import Food
from foods.services.base_foods_etl import import_base_foods_from_rows


class BaseFoodsEtlTests(TestCase):
    def setUp(self):
        super().setUp()
        Food.objects.filter(ean="").delete()
    
    def test_idempotent_import_and_case_insensitive_czech_matching(self):
        rows = [
            {
                "name": "Čočka červená suchá",
                "unit": "g",
                "kcal_per_100": "352",
                "protein_per_100": "24.6",
                "carbs_per_100": "60.1",
                "fat_per_100": "1.1",
            },
            {
                "name": "Mléko polotučné 1,5 %",
                "unit": "ml",
                "kcal_per_100": "47",
                "protein_per_100": "3.3",
                "carbs_per_100": "4.8",
                "fat_per_100": "1.5",
            },
        ]

        first = import_base_foods_from_rows(rows)
        self.assertEqual((first.created, first.updated, first.unchanged), (2, 0, 0))
        self.assertEqual(Food.objects.filter(ean="").count(), 2)

        # Opakovaný běh se stejným obsahem -> beze změny
        second = import_base_foods_from_rows(rows)
        self.assertEqual((second.created, second.updated, second.unchanged), (0, 0, 2))

        # Aktualizace existující položky s jinou velikostí písmen a mezerami navíc
        updated_rows = [
            {
                "name": "  čočka červená suchá  ",
                "unit": "g",
                "kcal_per_100": "350",
                "protein_per_100": "24.6",
                "carbs_per_100": "60.1",
                "fat_per_100": "1.1",
            }
        ]
        third = import_base_foods_from_rows(updated_rows)
        self.assertEqual((third.created, third.updated, third.unchanged), (0, 1, 0))
        self.assertEqual(Food.objects.filter(ean="").count(), 2)
        lentils = Food.objects.get(ean="", name__iexact="čočka červená suchá")
        self.assertEqual(lentils.kcal_per_100, Decimal("350.00"))

    def test_does_not_overwrite_ean_food_with_same_name(self):
        unique_name = "Testovací jablko odrůda X"
        ean_food = Food.objects.create(
            ean="8594001234567",
            name=unique_name,
            unit="g",
            kcal_per_100=Decimal("55.00"),
            protein_g=Decimal("0.30"),
            carbs_g=Decimal("14.00"),
            sugars_g=Decimal("10.00"),
            fat_g=Decimal("0.20"),
            saturated_fat_g=Decimal("0.00"),
            fibers_g=Decimal("2.40"),
            salt_g=Decimal("0.00"),
        )

        stats = import_base_foods_from_rows(
            [
                {
                    "name": unique_name,
                    "kcal_per_100": 52,
                    "protein_per_100": 0.3,
                    "carbs_per_100": 13.8,
                    "fat_per_100": 0.2,
                }
            ]
        )
        self.assertEqual(
            stats.created,
            1,
            msg=f"Neočekávaný výsledek: stats={stats}, rows={list(Food.objects.filter(name=unique_name).values('id', 'ean', 'is_active'))}",
        )
        self.assertEqual(Food.objects.filter(name=unique_name).count(), 2)
        ean_food.refresh_from_db()
        self.assertEqual(ean_food.kcal_per_100, Decimal("55.00"))

    def test_command_imports_nutridatabaze_csv_format(self):
        csv_content = (
            "Název potraviny;Energie [kcal];Bílkoviny [g];Sacharidy celkové [g];Tuky celkové [g];Vláknina celková [g];Sodík [mg]\n"
            "Brambory rané syrové;71,5;1,8;15,9;0,1;1,8;6\n"
        )
        with tempfile.TemporaryDirectory() as tmpdir:
            csv_path = Path(tmpdir) / "nutridb.csv"
            csv_path.write_text(csv_content, encoding="utf-8")
            call_command("import_base_foods", file=str(csv_path))

        potato = Food.objects.get(ean="", name="Brambory rané syrové")
        self.assertEqual(potato.kcal_per_100, Decimal("71.50"))
        self.assertEqual(potato.protein_g, Decimal("1.80"))
        self.assertEqual(potato.fibers_g, Decimal("1.80"))