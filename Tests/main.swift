// Logic checks that run on the Mac without the simulator:
//   sh Tests/run.sh
import Foundation

var failures = 0
func check<T: Equatable>(_ name: String, _ got: T, _ want: T) {
    if got != want { failures += 1; print("FAIL \(name): got \(got), want \(want)") } else { print("ok   \(name)") }
}
func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
    Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
}
let today = day(2026, 12, 27)
func parse(_ text: String) -> ReceiptScan { ReceiptParser.parse(text.components(separatedBy: "\n"), today: today) }

// MARK: Fees for several units in one order
var input = FeeInput(soldPrice: 50, shippingCharged: 10, itemCost: 10, shippingCost: 8)
// 13.6% of 60 + 0.40
check("one unit fees", FeeCalculator.calculateOrder(input, quantity: 1).totalFees.cents, 8.56)
// 13.6% of 110 + one 0.40
let two = FeeCalculator.calculateOrder(input, quantity: 2)
check("two unit fees", two.totalFees.cents, 15.36)
check("two unit profit", two.profit.cents, (110 - 15.36 - 20 - 8.0).cents)
input = FeeInput(soldPrice: 100, category: CategoryCatalog.category(id: "csa-sneakers"))
check("sneakers under 150 each keep 13.6%", FeeCalculator.calculateOrder(input, quantity: 2).totalFees.cents, 27.60)
input.soldPrice = 160
check("sneakers over 150 waive order fee", FeeCalculator.calculateOrder(input, quantity: 2).totalFees.cents, 25.60)
input = FeeInput(soldPrice: 4)
check("order fee uses order total", FeeCalculator.calculateOrder(input, quantity: 3).totalFees.cents, (12 * 0.136 + 0.40).cents)
input = FeeInput(soldPrice: 50, storeType: .basic)
check("Basic store rate", FeeCalculator.calculateOrder(input, quantity: 1).totalFees.cents, 6.75)

// MARK: Receipts
var r = parse("""
Walmart
Save money. Live better.
SCOTCH PACKING TAPE 6.97
BUBBLE MAILERS 12.48
SUBTOTAL 19.45
TAX 1 6.000 % 1.17
TOTAL 20.62
CASH TEND 40.00
CHANGE DUE 19.38
12/14/26 15:22:10
""")
check("walmart", r, ReceiptScan(merchant: "Walmart", total: 20.62, date: day(2026, 12, 14), category: .shippingSupplies))

r = parse("""
UNITED STATES POSTAL SERVICE
123 MAIN ST
11/03/2026 02:15 PM
Priority Mail 1 $9.85
Medium Flat Rate Box
Grand Total: $9.85
Credit Card Remit $9.85
""")
check("usps", r, ReceiptScan(merchant: "USPS", total: 9.85, date: day(2026, 11, 3), category: .postage))

r = parse("""
SHELL
WELCOME
DATE 2026-10-05
UNLEADED PUMP 04
GALLONS 11.204
PRICE/GAL $3.299
FUEL TOTAL $36.96
""")
check("gas", r, ReceiptScan(merchant: "Shell", total: 36.96, date: day(2026, 10, 5), category: .gas))
check("gas not deducted twice", ExpenseCategory.gas.suggestedDeduction(for: 36.96), 0)

r = parse("""
JOE'S CORNER GRILL
Server: Amy
Dec 2, 2026 12:41 PM
Burger 12.00
Subtotal 24.00
Tax 1.44
Total 25.44
Tip 5.00
Total Paid 30.44
""")
check("meal", r, ReceiptScan(merchant: "Joe's Corner Grill", total: 30.44, date: day(2026, 12, 2), category: .meals))
check("meal is half", ExpenseCategory.meals.suggestedDeduction(for: 30.44), 15.22)

r = parse("""
Order Summary
Amazon.com
Order placed December 1, 2026
Thermal labels 4x6
Item total: $1,018.99
Order Total: $1,100. 51
""")
check("amazon", r, ReceiptScan(merchant: "Amazon", total: 1100.51, date: day(2026, 12, 1), category: .shippingSupplies))

r = parse("Goodwill\nWomens shoes 7.99\nTotal\n$8.47\n5-Nov-26")
check("price on next line", r, ReceiptScan(merchant: "Goodwill", total: 8.47, date: day(2026, 11, 5), category: .inventory))

r = parse("Corner Shop\nThing 4.00\nOther 6.50\nCASH 20.00\nCHANGE 9.50")
check("no total label", r.total, 6.50)
check("empty", parse(""), ReceiptScan())
check("future date ignored", ReceiptParser.date(in: ["EXP 08/31/2029"], today: today), nil)
check("impossible date ignored", ReceiptParser.date(in: ["02/30/2026"], today: today), nil)
check("phone number isn't a date", ReceiptParser.date(in: ["410-555-1234", "12-34-5678"], today: today), nil)
check("whole words", ReceiptParser.contains("ups", in: "paper cups"), false)
check("zero balance ignored", parse("Acme\nTotal 45.00\nBalance due 0.00").total, 45)

// Label and price arrive as separate pieces, on a tilted photo.
let tilt = 0.05
func piece(_ text: String, _ x: Double, _ y: Double) -> TextFragment {
    TextFragment(text: text, minX: x, midX: x + 0.1, midY: y + tilt * (x + 0.1), height: 0.02, slope: tilt)
}
check("tilted rows", ReceiptParser.rows(from: [
    piece("$20.62", 0.75, 0.53), piece("SUBTOTAL", 0.05, 0.50), piece("TOTAL PAID", 0.05, 0.53), piece("$19.45", 0.75, 0.50),
]), ["SUBTOTAL $19.45", "TOTAL PAID $20.62"])

// Pieces exactly as Apple's text recognition returned them for a receipt tilted 3 degrees.
// Many slopes are wrongly near zero, which used to turn the $50.00 cash into the total.
let photo: [(text: String, minX: Double, midX: Double, midY: Double, height: Double, slope: Double)] = [
    ("WALMART SUPERCENTER", 0.0736, 0.2615, 0.1093, 0.0260, -0.0375),
    ("1200 MAIN ST", 0.0800, 0.1992, 0.1529, 0.0254, -0.0307),
    ("12/20/2026", 0.0823, 0.1819, 0.1953, 0.0256, 0.0000),
    ("BUBBLE MAILERS 25CT", 0.0888, 0.2755, 0.2742, 0.0260, -0.0328),
    ("PACKING TAPE 6PK", 0.0930, 0.2504, 0.3164, 0.0255, -0.0318),
    ("SHIPPING BOXES", 0.0953, 0.2331, 0.3582, 0.0260, -0.0021),
    ("SUBTOTAL", 0.1017, 0.1819, 0.4433, 0.0247, -0.0083),
    ("TAX 7.000%", 0.1043, 0.2049, 0.4855, 0.0296, -0.0155),
    ("TOTAL", 0.1111, 0.1612, 0.5262, 0.0203, 0.0000),
    ("CASH TEND", 0.1128, 0.2015, 0.5670, 0.0247, -0.0044),
    ("CHANGE DUE", 0.1150, 0.2145, 0.6078, 0.0246, 0.0000),
    ("14:32", 0.7664, 0.8158, 0.1722, 0.0194, -0.0371),
    ("12.97", 0.7729, 0.8226, 0.2570, 0.0243, 0.0000),
    ("9.48", 0.7952, 0.8355, 0.2965, 0.0233, 0.0000),
    ("15.00", 0.7796, 0.8291, 0.3392, 0.0255, 0.0062),
    ("37.45", 0.7842, 0.8346, 0.4215, 0.0238, -0.0381),
    ("2.62", 0.8061, 0.8464, 0.4622, 0.0233, 0.0000),
    ("40.07", 0.7926, 0.8411, 0.5037, 0.0223, -0.0069),
    ("50.00", 0.7952, 0.8442, 0.5451, 0.0233, 0.0000),
    ("9.93", 0.8169, 0.8574, 0.5867, 0.0240, -0.0267),
]
let photoRows = ReceiptParser.rows(from: photo.map {
    TextFragment(text: $0.text, minX: $0.minX, midX: $0.midX, midY: $0.midY, height: $0.height, slope: $0.slope)
})
check("3 degree photo rows", Array(photoRows.suffix(5)),
      ["SUBTOTAL 37.45", "TAX 7.000% 2.62", "TOTAL 40.07", "CASH TEND 50.00", "CHANGE DUE 9.93"])
check("3 degree photo total", ReceiptParser.parse(photoRows, today: today).total, 40.07)
check("cash amount isn't the total", ReceiptParser.total(in: ["Total 8.47", "Cash amount 20.00", "Total cash 20.00"]), 8.47)
check("zero tax keeps shipping", ReceiptParser.total(in: ["Subtotal 27.50", "Shipping 5.00", "Tax 0.00", "Total 32.50"]), 32.50)
check("one untaxed item keeps shipping", ReceiptParser.total(in: ["Poly mailers 27.50", "Subtotal 27.50", "Shipping 5.00", "Tax 0.00", "Total 32.50"]), 32.50)

print(failures == 0 ? "All checks passed" : "\(failures) checks failed")
exit(failures == 0 ? 0 : 1)
