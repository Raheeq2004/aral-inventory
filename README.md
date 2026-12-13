# Aral Inventory

A warehouse inventory app for **Aral**. Stock keepers scan an item's QR label and a shelf label, enter the quantity, and the stock updates in real time. Admins see every movement, fix mistakes, manage staff, import new items and export reports.

Built with **Flutter** (Android, iOS, web) and **Firebase** (Authentication + Realtime Database).

---

## The two roles

|                 | Stock keeper                                                                                                    | Admin                                                                                                                           |
| --------------- | --------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| **Main screen** | 3-step scanner: item → location → quantity                                                                      | Dashboard · Transactions · Reports · Staff · Import                                                                             |
| **Can do**      | Record IN (received) and OUT (issued) movements, also **offline** (saved on the phone, synced when back online) | Edit or reverse a transaction, approve / deactivate staff, import items from Excel, print QR labels, export Excel / PDF reports |
| **Account**     | Signs up in the app (email or Google) → waits for an admin to approve                                           | Set by hand in the Firebase console (sign-up can never create an admin)                                                         |

---

## Features

- **QR scanning** of items (`ITM-<id>`) and locations (`WH1-A3-03`), or typing the code by hand.
- **Offline first:** items and locations are kept on the phone; transactions saved offline sync automatically, each one exactly once.
- **Safe stock:** every stock change is an atomic Firebase transaction; stock can never go below zero, and transaction numbers (`tx_001`…) are never reused.
- **Admin dashboard:** IN / OUT totals for today, the last 7 days and the last 4 weeks, plus the latest movements.
- **Transactions:** filters (date, IN/OUT, warehouse, length, sort), edit with a reason, reverse (cancel) a transaction.
- **Reports:** stock as of any date and movements per period, exported to **Excel** or **PDF**.
- **Staff:** pending / active / inactive / declined lists, approve, deactivate, decline.
- **Import:** check an Excel file (new / existing / errors), save new items and print their QR labels.

---

## Run it

**Requirements:** Flutter (Dart SDK 3.13 or newer), and access to the team's Firebase project.

```bash
git clone https://github.com/Raheeq2004/aral-inventory.git
cd aral-inventory
flutter pub get

flutter run -d chrome      # web
flutter run                # a connected Android phone / emulator
```

Checks before every push:

```bash
flutter analyze            # must say: No issues found!
flutter test               # all tests must pass
```

---

## Firebase setup

The app is already connected to the project in `lib/firebase_options.dart` (generated with `flutterfire configure`).

| Part                  | What we use                                                                                                                                                       |
| --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Authentication**    | Email / password and Google sign-in                                                                                                                               |
| **Realtime Database** | `items`, `locations`, `transactions`, `users`, `counters/transactions`, `syncedClients`                                                                           |
| **Security rules**    | `database.rules.json` in this repo: only signed-in, approved users can read; only admins can approve staff or edit item details; nobody can make themselves admin |

Publish the rules after changing them:

```bash
firebase deploy --only database
```

**Make an admin:** in the Firebase console → Realtime Database → `users/<uid>`, set `role` to `admin` and `status` to `approved`.

---

## Project structure

```
lib/
  main.dart              app start: Firebase, connectivity, providers
  Landing/               splash / landing page
  Auth/                  login, sign-up, role gate (admin or stock keeper)
  StockKeeper/           3-step scanner, pending (offline) list, sync
  Admin/
    DashboardPage/       totals and latest movements
    TransactionPage/     list + filters
    TransactionDetailPage/  edit / reverse
    ReportsPage/         stock and movement reports, Excel / PDF export
    StaffPage/           approve / deactivate staff
    ImportPage/          Excel import + QR label printing
    Models/  providers/  data classes and Firebase access
  SharedComponents/      widgets used by both roles (chips, badges, formatters…)
  Theme/                 colours, spacing, text styles
test/                    unit tests
tool/generate_labels.dart  one-time QR label PDF generator (see the file header)
```

---

## QR labels for existing items

```bash
dart run tool/generate_labels.dart <items-export.json> [--size a4|thermal] [--from N --to N]
```

Export `items` as JSON from the Firebase console first. New items get their labels from the Import page in the app.

---

## Team

Capstone project. Team members: Joud Musa, Raheeq Mheidat, Dina Khabbazeh
