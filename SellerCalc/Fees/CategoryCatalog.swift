import Foundation

/// eBay.com (US) final value fee schedules.
/// Source: eBay "Selling fees" (id=4822) and "Store selling fees" (id=4809) help pages, checked October 2026.
/// Update the numbers here when eBay changes its fees.
enum CategoryCatalog {
    static let lastVerified = "October 2026"

    // Shared schedules
    private static let std = FeeSchedule.tiered(13.6, upTo: 7_500)        // most categories, no Store / Starter
    private static let storeStd = FeeSchedule.tiered(12.7, upTo: 2_500)   // most categories, Basic+ Store
    private static let mediaStd = FeeSchedule.tiered(15.3, upTo: 7_500)
    private static let mediaStore = FeeSchedule.tiered(15.3, upTo: 2_500)
    private static let cardsStd = FeeSchedule.tiered(13.25, upTo: 7_500)
    private static let cardsStore = FeeSchedule.tiered(12.35, upTo: 2_500)
    private static let nft = FeeSchedule.flat(5)

    private static func simple(_ id: String, _ name: String) -> FeeCategory {
        FeeCategory(id: id, group: name, name: name, standard: std, store: storeStd)
    }

    static let all: [FeeCategory] = [
        simple("antiques", "Antiques"),
        FeeCategory(id: "art", group: "Art", name: "Art (most)", standard: std, store: storeStd),
        simple("baby", "Baby"),
        FeeCategory(id: "books", group: "Books & Magazines", name: "Books & Magazines",
                    standard: mediaStd, store: mediaStore),

        FeeCategory(id: "bi", group: "Business & Industrial", name: "Business & Industrial (most)",
                    standard: std, store: storeStd),
        FeeCategory(id: "bi-heavy", group: "Business & Industrial", name: "Heavy Equipment, Presses & Food Trucks",
                    detail: "Heavy Equipment · Commercial Printing Presses · Food Trucks, Trailers & Carts",
                    standard: .tiered(3, upTo: 15_000, then: 0.5),
                    store: .tiered(2.5, upTo: 15_000, then: 0.5)),

        FeeCategory(id: "cameras", group: "Cameras & Photo", name: "Cameras & Photo (most)",
                    detail: "Cameras, lenses, drones and other cameras & photo gear",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),
        FeeCategory(id: "cameras-accs", group: "Cameras & Photo", name: "Accessories, Parts & Tripods",
                    detail: "Camera, Drone & Photo Accessories (except memory cards) · Replacement Parts & Tools · Tripods & Supports · Other Cameras & Photo",
                    standard: std, store: storeStd),

        FeeCategory(id: "phones", group: "Cell Phones & Accessories", name: "Cell Phones & Smartphones (most)",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),
        FeeCategory(id: "phone-accs", group: "Cell Phones & Accessories", name: "Cell Phone Accessories",
                    detail: "Cases, chargers, mounts, etc. (except memory cards)",
                    standard: std, store: storeStd),

        FeeCategory(id: "csa", group: "Clothing, Shoes & Accessories", name: "Clothing, Shoes & Accessories (most)",
                    standard: std, store: storeStd),
        FeeCategory(id: "csa-sneakers", group: "Clothing, Shoes & Accessories", name: "Athletic Shoes (Men's & Women's)",
                    detail: "Sneakers: lower rate and no per-order fee when the total is $150 or more",
                    standard: .whole([(149.99, 13.6), (nil, 8)], waivePerOrderAt: 150),
                    store: .whole([(149.99, 12.7), (nil, 7)], waivePerOrderAt: 150)),
        FeeCategory(id: "csa-handbags", group: "Clothing, Shoes & Accessories", name: "Women's Bags & Handbags",
                    standard: .whole([(2_000, 15), (nil, 9)]),
                    store: .whole([(2_000, 13), (nil, 7)])),

        FeeCategory(id: "coins", group: "Coins & Paper Money", name: "Coins & Paper Money (most)",
                    standard: cardsStd, store: .tiered(9, upTo: 4_000)),
        FeeCategory(id: "bullion", group: "Coins & Paper Money", name: "Bullion",
                    standard: .whole([(7_500, 13.6), (nil, 7)]),
                    store: .whole([(1_500, 7.5), (10_000, 5), (nil, 4.5)])),

        FeeCategory(id: "collectibles", group: "Collectibles", name: "Collectibles (most)",
                    standard: std, store: storeStd),
        FeeCategory(id: "comics-nonsport", group: "Collectibles", name: "Comic Books & Non-Sport Trading Cards",
                    standard: cardsStd, store: cardsStore),

        FeeCategory(id: "computers", group: "Computers/Tablets & Networking", name: "Computers & Networking (most)",
                    detail: "Networking, software, components not listed below, etc.",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),
        FeeCategory(id: "computers-major", group: "Computers/Tablets & Networking", name: "Laptops, Desktops, Tablets & Core Parts",
                    detail: "Laptops · Desktops & All-In-Ones · Tablets & eReaders · CPUs · RAM · Motherboards · Hard Drives (HDD/SSD/NAS) · Monitors · Printers",
                    standard: std, store: .tiered(7.35, upTo: 2_500)),
        FeeCategory(id: "computers-accs", group: "Computers/Tablets & Networking", name: "Computer Accessories & Cables",
                    detail: "Cables & Connectors · Keyboards & Mice · Laptop/Desktop Accessories · 3D Printer Consumables & Parts · Power Protection · Tablet Accessories · Other Computers & Networking",
                    standard: std, store: storeStd),

        FeeCategory(id: "ce", group: "Consumer Electronics", name: "Consumer Electronics (most)",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),
        FeeCategory(id: "ce-accs", group: "Consumer Electronics", name: "Electronics Accessories & Parts",
                    detail: "Batteries & Power · Portable Audio Accessories · TV/Video/Audio Accessories & Parts · Car Electronics & GPS Accessories · VR Cases, Parts & Accessories",
                    standard: std, store: storeStd),

        simple("crafts", "Crafts"),
        simple("dolls", "Dolls & Bears"),
        simple("ent-mem", "Entertainment Memorabilia"),
        simple("health", "Health & Beauty"),
        simple("home", "Home & Garden"),

        FeeCategory(id: "jewelry", group: "Jewelry & Watches", name: "Jewelry (most)",
                    standard: .whole([(5_000, 15), (nil, 9)]),
                    store: .whole([(5_000, 13), (nil, 7)])),
        FeeCategory(id: "watches", group: "Jewelry & Watches", name: "Watches, Parts & Accessories",
                    standard: .marginal([(1_000, 15), (7_500, 6.5), (nil, 3)]),
                    store: .marginal([(1_000, 12.5), (5_000, 4), (nil, 3)])),

        FeeCategory(id: "motors-parts", group: "eBay Motors", name: "Parts & Accessories (most)",
                    detail: "Also Automotive Tools & Supplies and Safety & Security Accessories. Vehicles use separate Motors fees.",
                    standard: std, store: .tiered(11.5, upTo: 1_000)),
        FeeCategory(id: "motors-tires", group: "eBay Motors", name: "Tires",
                    detail: "Car/Truck, ATV, Motorcycle, Trailer, Golf Cart, Aircraft & Commercial Truck tires; Performance Wheels & Tires",
                    standard: std, store: .tiered(9.5, upTo: 1_000)),
        FeeCategory(id: "motors-apparel", group: "eBay Motors", name: "Apparel, Protective Gear & Merchandise",
                    standard: std, store: .tiered(12.7, upTo: 1_000)),
        FeeCategory(id: "motors-tech", group: "eBay Motors", name: "In-Car Technology, GPS & Security",
                    standard: std, store: .tiered(9.35, upTo: 1_000)),

        FeeCategory(id: "movies", group: "Movies & TV", name: "Movies & TV",
                    standard: mediaStd, store: mediaStore),

        FeeCategory(id: "music", group: "Music", name: "Music (most)",
                    detail: "CDs, cassettes and other music media",
                    standard: mediaStd, store: mediaStore),
        FeeCategory(id: "vinyl", group: "Music", name: "Vinyl Records",
                    standard: std, store: storeStd),

        FeeCategory(id: "mi", group: "Musical Instruments & Gear", name: "Musical Instruments & Gear (most)",
                    standard: std, store: .tiered(10.35, upTo: 2_500)),
        FeeCategory(id: "mi-guitars", group: "Musical Instruments & Gear", name: "Guitars & Basses",
                    standard: .tiered(6.7, upTo: 7_500), store: .tiered(6.7, upTo: 2_500)),
        FeeCategory(id: "mi-proaudio", group: "Musical Instruments & Gear", name: "DJ & Pro Audio Equipment",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),

        FeeCategory(id: "nft", group: "NFTs", name: "All NFT categories",
                    detail: "Art, CCG, Emerging, Movie, Music, Non-Sport and Sport Trading Card NFTs",
                    standard: nft, store: nft),

        simple("pets", "Pet Supplies"),
        simple("pottery", "Pottery & Glass"),
        simple("services", "Specialty Services"),
        simple("sporting", "Sporting Goods"),

        FeeCategory(id: "sports-mem", group: "Sports Mem, Cards & Fan Shop", name: "Memorabilia & Fan Shop (most)",
                    standard: std, store: storeStd),
        FeeCategory(id: "sports-cards", group: "Sports Mem, Cards & Fan Shop", name: "Sports Trading Cards",
                    standard: cardsStd, store: cardsStore),

        FeeCategory(id: "stamps", group: "Stamps", name: "Stamps",
                    standard: std, store: .tiered(9.7, upTo: 2_500)),

        FeeCategory(id: "toys", group: "Toys & Hobbies", name: "Toys & Hobbies (most)",
                    standard: std, store: storeStd),
        FeeCategory(id: "ccg", group: "Toys & Hobbies", name: "Collectible Card Games",
                    detail: "Trading card game singles, sealed product, etc.",
                    standard: cardsStd, store: cardsStore),

        FeeCategory(id: "vg", group: "Video Games & Consoles", name: "Video Games & Consoles (most)",
                    standard: std, store: .tiered(9.35, upTo: 2_500)),
        FeeCategory(id: "vg-games", group: "Video Games & Consoles", name: "Video Games, Accessories & Parts",
                    standard: std, store: storeStd),
        FeeCategory(id: "vg-consoles", group: "Video Games & Consoles", name: "Video Game Consoles",
                    standard: std, store: .tiered(7.35, upTo: 2_500)),

        FeeCategory(id: "other", group: "Everything Else", name: "All other categories",
                    standard: std, store: storeStd),
    ]

    static let defaultCategory: FeeCategory = all.first { $0.id == "other" }!

    static func category(id: String) -> FeeCategory {
        all.first { $0.id == id } ?? defaultCategory
    }

    /// Group names in catalog order, without duplicates.
    static func groups(in categories: [FeeCategory]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for category in categories where !seen.contains(category.group) {
            seen.insert(category.group)
            result.append(category.group)
        }
        return result
    }
}
