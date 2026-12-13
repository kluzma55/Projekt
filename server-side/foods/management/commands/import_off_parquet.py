from django.core.management.base import BaseCommand, CommandError

from foods.services.off_parquet_etl import import_off_parquet


class Command(BaseCommand):
    help = "Importuje CZ/SK/859 produkty z lokálního Open Food Facts Parquet dumpu pomocí DuckDB."

    def add_arguments(self, parser):
        parser.add_argument(
            "--file",
            required=True,
            help="Cesta k lokálnímu .parquet souboru Open Food Facts.",
        )
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Spustí filtrování a validaci nanečisto bez zápisu do databáze.",
        )
        parser.add_argument(
            "--limit",
            type=int,
            default=None,
            help="Maximální počet vyfiltrovaných řádků z Parquet souboru (pro rychlý test).",
        )
        parser.add_argument(
            "--chunk-size",
            type=int,
            default=1000,
            help="Velikost dávky pro bulk_create/bulk_update (výchozí: 1000).",
        )

    def handle(self, *args, **options):
        file_path = options["file"]
        dry_run = options["dry_run"]
        limit = options["limit"]
        chunk_size = options["chunk_size"]

        self.stdout.write(f"Analyzuji OFF Parquet dump: {file_path}...")
        try:
            stats = import_off_parquet(
                file_path,
                dry_run=dry_run,
                limit=limit,
                chunk_size=chunk_size,
            )
        except FileNotFoundError as exc:
            raise CommandError(str(exc)) from exc

        prefix = "[DRY-RUN] " if dry_run else ""
        self.stdout.write(
            self.style.SUCCESS(
                f"{prefix}OFF Parquet import dokončen | načteno z DuckDB: {stats.scanned}, "
                f"vytvořeno: {stats.created}, upraveno: {stats.updated}, "
                f"beze změny: {stats.unchanged}, zahozeno nevalidních: {stats.discarded}"
            )
        )