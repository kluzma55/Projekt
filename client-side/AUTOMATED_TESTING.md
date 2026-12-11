# Automatizované regresní testování – Calculate

## 1. Účel
Automatizované regresní testování slouží k ověřování funkčnosti již implementovaných částí aplikace při dalším vývoji. Cílem je včasné odhalení chyb a omezení opakovaného ručního testování.

## 2. Zdroj testů
Testy jsou uloženy v adresáři `client-side/test/`. Vycházejí z existujících unit a widget testů jednotlivých členů týmu a jsou doplněny na základě požadavků a uživatelských scénářů v Jiře.

Testovací databáze jsou izolovány od uživatelských dat.

## 3. Lokální spuštění testů
V adresáři `client-side` spustit:

```powershell
flutter pub get
flutter test
```

Statickou analýzu lze spustit příkazem:

```powershell
flutter analyze --no-fatal-infos
```

## 4. Automatické spuštění pomocí GitHub Actions
Konfigurace je uložena v souboru `.github/workflows/flutter-ci.yml`.

Testování se automaticky spouští při vytvoření nebo aktualizaci pull requestu do větve `master`.

Workflow zahrnuje:
- Přípravu prostředí Ubuntu.
- Instalaci Flutteru 3.50.1 a SQLite.
- Stažení závislostí.
- Statickou analýzu.
- Spuštění všech regresních testů.

Výsledky jsou dostupné v sekci Checks příslušného pull requestu a na kartě Actions v repozitáři.

Po začlenění workflow do hlavní větve bude možné spustit testování také ručně prostřednictvím Actions → Flutter Regression Tests → Run workflow.

## 5. Vyhodnocení výsledků
- Zelená kontrola – všechny kroky proběhly úspěšně.
- Červená kontrola – některý krok selhal. Podrobnosti jsou dostupné v logu GitHub Actions.
- Probíhající kontrola – testování ještě nebylo dokončeno.

Při neúspěšném testování je nutné identifikovat příčinu, provést opravu a znovu nahrát změny do příslušné větve. Testování se automaticky zopakuje.

## 6. Přidávání nových testů
Nové testy se ukládají do adresáře `client-side/test/` nebo jeho podadresářů. Název souboru musí končit `_test.dart`.

Při přidání nového testu není nutné upravovat konfiguraci GitHub Actions. Test je automaticky zahrnut do testovací sady.

Při práci s databázemi je nutné zajistit izolované testovací prostředí, například pomocí pomocné třídy `TestDatabaseScope`.

## 7. Výsledky implementace TP-74

| Ukazatel | Před úpravou | Po úpravě |
|---|---:|---:|
| Celkový počet testů | 123 | 134 |
| Úspěšné testy | 84 | 134 |
| Neúspěšné testy | 39 | 0 |
| Úspěšnost | 68,3 % | 100 % |

Původní neúspěšné paralelní testování bylo způsobeno zejména kolizemi při přístupu ke sdíleným testovacím databázím. Při sekvenčním spuštění původních 123 testů všechny prošly.

V rámci TP-74 bylo doplněno 11 testů, rozšířeny existující testovací scénáře a opravena chyba zaokrouhlování průměrného tempa aktivity.

Automatizace byla ověřena třemi běhy:
1. Úspěšné spuštění všech 134 testů.
2. Správná detekce záměrně neúspěšného testu (134 úspěšných, 1 neúspěšný).
3. Opětovné úspěšné spuštění po odstranění záměrně chybného testu.

Na fyzickém zařízení s Androidem 13 bylo ověřeno spuštění aplikace a zápis vlastní aktivity včetně výpočtu tempa.

## 8. Omezení
Automatizované testování nenahrazuje veškeré ruční a uživatelské testování. Vybrané integrační scénáře je nadále nutné ověřovat na fyzickém zařízení nebo emulátoru.

Neúspěšná kontrola je v pull requestu zobrazena, ale automatické blokování merge vyžaduje samostatné nastavení ochrany větve.

## 9. Související odkazy
- Jira TP-74: https://osu-team-callculate.atlassian.net/browse/TP-74
- Pull request: https://github.com/kluzma55/Projekt/pull/19
- GitHub Actions: https://github.com/kluzma55/Projekt/actions
- Úspěšný běh: https://github.com/kluzma55/Projekt/actions/runs/48800399283
- Ověření neúspěšného běhu: https://github.com/kluzma55/Projekt/actions/runs/48801096900