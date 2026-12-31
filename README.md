# LedgerFlow — Flutter Mobile App

Exact Flutter port of **LedgerFlow**: offline-first product inventory, advance-payment sales ledger, business insights charts, watermarked receipt generator (PNG & Print/PDF), JSON backup/restore, and CSV product import.

## Features Included
- **Products Catalog** — KPI strip, search by name/code/category, category filter chips, product photo cards, tap-to-sell, edit, and inline confirm delete.
- **Add / Edit Product** — Mandatory product picture (Camera or Gallery), auto-generated product code with prefix & refresh button, price, optional category, stock quantity, and notes.
- **Sell Product Sheet** — Customer details, quantity stepper, auto-set original price, sold price with live auto-calculated discount, Advance Order vs. Paid & Delivered toggle, quick advance buttons (`0%`, `25%`, `50%`, `75%`, `Full`), payment mode & description.
- **Sales Ledger** — Filtered KPI summary, search & sort, status tabs (`All`, `Paid`, `Advance`, `Unpaid`), Group by date toggle, date presets (`All Dates`, `Today`, `Last 7 Days`, `This Month`, `Custom Range`), Export Filtered CSV, View Receipt, Mark Paid / Delivered, Repeat Sale, and Delete.
- **Business Insights** — `7 Days`, `30 Days`, `90 Days`, `All Time` timeframes, KPI cards, Sales vs. Collected area chart (`fl_chart`), Order Payment Status donut chart with jump-to-sales legend, Top Products horizontal bar chart, Collections by Payment Mode bar chart, Key Takeaways, and Pending Balances to Collect.
- **Watermarked Receipts** — Live receipt preview with top teal accent bar, centered business logo or text watermark (adjustable opacity 3%–22%), full totals & payment history, native **Print / PDF** (`pdf` + `printing`), **Save PNG** (rendered via Flutter `Canvas`), and **Share** (`share_plus` for WhatsApp, email, etc.).
- **Backup & Import** — Full JSON backup & restore (`Merge` or `Replace`, 100% compatible with the LedgerFlow web app backup format!), CSV/JSON product import with live validation preview & update-by-code option, CSV exports, Load Sample Data, and Clear All Data.
- **Business Settings** — Business identity, currency presets (`$`, `PKR`, `₹`, `£`, `€`, `AED`, `SAR`), code & receipt prefixes, Light/Dark theme toggle, logo upload/remove, watermark opacity slider, and live preview.
- **100% Offline-First** — Powered by SQLite (`sqflite`) with automatic initial seed catalog and bundled product photos, plus live offline status banner (`connectivity_plus`).

## Quick Setup & Run

> Make sure you have the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.27+ / Dart 3.6+) installed.

1. Open a terminal inside this `flutter_app` folder:
   ```bash
   cd flutter_app
   ```

2. Generate native Android / iOS runner folders (preserves `lib/`, `assets/`, and `pubspec.yaml`):
   ```bash
   flutter create --org com.ledgerflow --project-name ledgerflow --platforms=android,ios .
   ```

3. Install packages:
   ```bash
   flutter pub get
   ```

4. Add camera & photo permissions for product pictures and business logo:
   - **iOS** — add inside `ios/Runner/Info.plist` `<dict>`:
     ```xml
     <key>NSCameraUsageDescription</key>
     <string>Take product photos for your offline catalog.</string>
     <key>NSPhotoLibraryUsageDescription</key>
     <string>Select product pictures and your business logo watermark.</string>
     <key>NSPhotoLibraryAddUsageDescription</key>
     <string>Save generated receipt images to your photo library.</string>
     ```
   - **Android** — add inside `android/app/src/main/AndroidManifest.xml` before `<application>`:
     ```xml
     <uses-permission android:name="android.permission.CAMERA" />
     <uses-permission android:name="android.permission.INTERNET" />
     ```
     (Internet permission is only used for downloading Google Fonts on first launch if online; all app data stays offline on device.)

5. Run on an emulator or physical device:
   ```bash
   flutter run
   ```

6. Build a release APK for Android:
   ```bash
   flutter build apk --release
   ```

## Folder Structure
```text
flutter_app/
├── pubspec.yaml
├── analysis_options.yaml
├── assets/
│   ├── app_icon.png
│   └── images/               # 6 bundled seed product photos
└── lib/
    ├── main.dart
    ├── theme/app_theme.dart
    ├── models/models.dart
    ├── data/
    │   ├── database_helper.dart
    │   ├── repository.dart
    │   └── seed_data.dart
    ├── providers/app_data_provider.dart
    ├── utils/
    │   ├── format.dart
    │   ├── image_helper.dart
    │   └── receipt_renderer.dart
    ├── widgets/
    │   ├── app_shell.dart
    │   ├── product_image.dart
    │   └── toast_helper.dart
    ├── screens/
    │   ├── products_screen.dart
    │   ├── sales_screen.dart
    │   ├── insights_screen.dart
    │   ├── backup_import_screen.dart
    │   └── settings_screen.dart
    └── modals/
        ├── product_form_sheet.dart
        ├── sell_product_sheet.dart
        ├── receipt_modal.dart
        └── settle_payment_modal.dart
```
# OrderBookerAPP
