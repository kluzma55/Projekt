from pathlib import Path

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError

from foods.services.base_foods_etl import import_base_foods_from_rows, load_base_food_rows

DEFAULT_DATASET_PATH = Path(settings.BASE_DIR) / "foods" / "data" / "base_foods_cz.json"


class Command(BaseCommand):
    help = "Importuje nebo aktualizuje základní suroviny bez EAN (ovoce, zelenina, maso, mléčné výrobky, přílohy)."

    def add_arguments(self, parser):
        parser.add_argument(
            "--file",
            type=str,
            default=str(DEFAULT_DATASET_PATH),
            help="Cesta k .json nebo .csv souboru se základními surovinami (výchozí: foods/data/base_foods_cz.json).",
        )
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Provede validaci a simulaci importu bez uložení změn do databáze.",
        )

    def handle(self, *args, **options):
        file_path = Path(options["file"])
        dry_run = bool(options["dry_run"])

        try:
            rows = load_base_food_rows(file_path)
        except (FileNotFoundError, ValueError) as exc:
            raise CommandError(str(exc)) from exc

        mode_label = " (DRY-RUN)" if dry_run else ""
        self.stdout.write(f"Spouštím import základních surovin{mode_label} z {file_path}...")

        stats = import_base_foods_from_rows(rows, dry_run=dry_run)

        self.stdout.write(
            self.style.SUCCESS(
                f"Import základních surovin dokončen{mode_label} | "
                f"vytvořeno: {stats.created}, upraveno: {stats.updated}, "
                f"beze změny: {stats.unchanged}, zahozeno nevalidních: {stats.discarded}"
            )
        )