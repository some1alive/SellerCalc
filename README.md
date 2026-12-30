# Seller Calc — eBay fees, inventory, expenses and mileage (iPhone)

A SwiftUI app for eBay resellers:

**Fees** — works like ebayfeescalculator.com, using eBay's current US fee schedules (verified October 2026):
- 50+ categories with the exact tiers, including the special cases (athletic shoes $150+, handbags, jewelry, watches, bullion, guitars, trading cards, Motors parts and tires, NFTs, heavy equipment)
- Store type: No Store / Starter (standard rates) vs Basic, Premium, Anchor, Enterprise (Store rates)
- Seller level: Top Rated (10% off with Top Rated Plus listings), Above Standard, Below Standard (+6% / +7%)
- Promoted Listings ad rate, international fee (1.65%), buyer sales tax, per-order fee ($0.30 / $0.40)
- Your costs → profit, margin, return on cost, **break-even price**, and **price needed for a target profit**
- Live results bar at the bottom as you type

**Inventory** — items and sales, connected:
- Save an item with a small photo, cost, sale price, quantity, category and shipping cost. It shows the expected fees, profit and break-even price using the store level in Settings.
- **Record Sale** takes units out of that item's stock and works out the profit. Sell part of a batch at a time, edit a sale, or delete it to put the units back.
- Bought more at a different price? *Buy More* starts a new batch with its own cost.
- Each sale keeps the fees it was recorded with, so changing Settings later doesn't change past sales.
- The Sales view shows the year's profit after deductible expenses and mileage. CSV export for stock and sales.

**Expenses** — receipts and deductions:
- Scan receipts, choose photos (up to 30 at once) or import PDFs. The phone reads the store, date and total, picks a category and suggests the amount to deduct. Nothing is uploaded.
- Correct anything before saving. Batches are listed under *Check these* until confirmed.
- Categories match IRS Schedule C lines. Gas and items to resell suggest $0, because the mileage rate and the item's cost already cover them.
- Yearly totals by category and CSV export.

**Mileage** — business mileage log:
- **GPS tracking**: tap *Start GPS Trip*, drive, tap *Finish*. Keeps recording in the background (blue location pill), shows your route on a map, filters GPS jitter and jumps, can be paused, and survives the app being closed (the trip comes back paused). Start/end addresses are filled in automatically.
- **Manual entry**: miles directly, or odometer start/end, with a round-trip ×2 option
- Purpose presets (sourcing, post office, supplies…), notes, edit/delete
- IRS business rate applied by trip date (2026: 72.5¢ Jan–Jun, 76¢ from Jul 1), or your own custom rate
- Yearly totals and deduction, grouped by month, **CSV export** for your tax preparer

**Settings** — calculator defaults (store, seller level, category, tax, ad rate), mileage rate, Store subscription prices, links to eBay's fee pages.

Data stays on the phone (SwiftData). No account, no server.

## Run it on your iPhone

Requires a Mac with **Xcode 16 or newer** and an iPhone on **iOS 17+**.

1. Clone or download this repository and open `SellerCalc.xcodeproj`.
2. Click the **SellerCalc** project → **SellerCalc** target → **Signing & Capabilities**.
   - Pick your **Team** (a free Apple ID works for installing on your own phone).
   - If Xcode complains about the bundle ID, change `com.example.SellerCalc` to something unique like `com.yourname.SellerCalc`.
3. Plug in your iPhone (or pick a simulator) and press **⌘R**.
4. On the phone, if prompted: Settings → General → VPN & Device Management → trust your developer certificate. You may also need to turn on Developer Mode (Settings → Privacy & Security).

With a free Apple ID the app must be re-installed from Xcode every 7 days; a paid developer account ($99/yr) removes that limit and lets you use TestFlight or the App Store.

### Testing GPS in the simulator
Start a trip, then in the Simulator menu choose **Features → Location → Freeway Drive** to watch miles accumulate.

### Location permission
The first GPS trip asks for location access — choose **Allow While Using App**. Background tracking works with that setting because the app declares the `location` background mode (`Config/Info.plist`).

## Project layout

```
SellerCalc/
  App/            App entry + tab view
  Fees/           FeeModels, CategoryCatalog (all rates), FeeCalculator, views
  Inventory/      Item and Sale models, stock, item and sale screens
  Expenses/       Categories, ReceiptReader (text recognition), ReceiptParser, screens
  Mileage/        Trip model, IRS rates, LocationTracker (GPS), views, CSV export
  Settings/       Settings screen
  Shared/         Number field, formatting
Config/Info.plist Background location + permission text
Tests/run.sh      Fee and receipt logic checks (run on the Mac: sh Tests/run.sh)
```

## Updating fees

eBay changes fees every year or so. All rates live in `SellerCalc/Fees/CategoryCatalog.swift` (one line per category with its standard and Store schedule). IRS mileage rates are in `SellerCalc/Mileage/MileageRates.swift` — add a new line each January.

Sources: eBay [Selling fees](https://www.ebay.com/help/selling/fees-credits-invoices/selling-fees?id=4822), [Store selling fees](https://www.ebay.com/help/selling/fees-credits-invoices/store-selling-fees?id=4809), IRS [standard mileage rates](https://www.irs.gov/tax-professionals/standard-mileage-rates).

Fee results are estimates; this isn't tax advice.

Not affiliated with or endorsed by eBay.

## License

[MIT](LICENSE)
