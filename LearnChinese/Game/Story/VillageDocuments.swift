//
//  VillageDocuments.swift
//  LearnChinese
//
//  Things the player reads: the rental ads, the tenant rules and the contract.
//

import Foundation

nonisolated struct VillagePaper: Sendable {
    struct Row: Sendable, Identifiable {
        let zh: String
        let en: String
        var id: String { zh }
    }

    struct Sheet: Sendable, Identifiable {
        let heading: String
        let headingEnglish: String
        let rows: [Row]
        var id: String { heading }
    }

    let title: String
    let titleEnglish: String
    let sheets: [Sheet]

    /// Every Chinese string on the paper, for collecting the vocabulary it uses.
    var text: String {
        ([title] + sheets.flatMap { [$0.heading] + $0.rows.map(\.zh) }).joined(separator: "\n")
    }
}

nonisolated enum VillageDocuments {
    static func paper(for document: VillageDocument, in state: VillageState) -> VillagePaper {
        switch document {
        case .ads: ads
        case .rules: rules
        case .contract: contract(state)
        }
    }

    private static func row(_ zh: String, _ en: String) -> VillagePaper.Row {
        VillagePaper.Row(zh: zh, en: en)
    }

    private static func ad(_ apartment: VillageApartment, rooms: String, roomsEnglish: String) -> VillagePaper.Sheet {
        VillagePaper.Sheet(
            heading: "\(apartment.name)出租",
            headingEnglish: "Apartment \(apartment == .a ? "A" : "B") for rent",
            rows: [
                row("地址：\(apartment.address)", "Address: \(apartment.addressEnglish)"),
                row("面积：\(apartment.squareMetres)平方米", "Area: \(apartment.squareMetres) square metres"),
                row("房租：每月\(apartment.listedRent)元", "Rent: \(apartment.listedRent) yuan a month"),
                row(rooms, roomsEnglish),
                row("看房请联系青瓦中介", "To view, contact Qingwa Agency")
            ]
        )
    }

    static let ads = VillagePaper(
        title: "布告栏",
        titleEnglish: "Notice board",
        sheets: [
            ad(.a, rooms: "一间卧室，一个客厅，有阳台", roomsEnglish: "One bedroom, one living room, with a balcony"),
            ad(.b, rooms: "一间卧室，一间书房，有电梯", roomsEnglish: "One bedroom, one study, with an elevator"),
            VillagePaper.Sheet(
                heading: "刘师傅维修",
                headingEnglish: "Master Liu's repairs",
                rows: [
                    row("空调、热水器、洗衣机", "Air conditioners, water heaters, washing machines"),
                    row("东西坏了，请联系刘师傅", "If something breaks, contact Master Liu"),
                    row("地址：青瓦路，红灯笼旁边", "Address: Qingwa Road, by the red lantern")
                ]
            )
        ]
    )

    static let rules = VillagePaper(
        title: "房客规定",
        titleEnglish: "Tenant rules",
        sheets: [
            VillagePaper.Sheet(
                heading: "林女士的公寓",
                headingEnglish: "Ms. Lin's apartment",
                rows: [
                    row("一、请保持公寓干净。", "1. Please keep the apartment clean."),
                    row("二、晚上十点以后请安静。", "2. Please be quiet after ten at night."),
                    row("三、不可以有室友。", "3. No roommates."),
                    row("四、房租每月一号付款。", "4. Rent is paid on the first of each month."),
                    row("五、东西坏了，请马上联系房东。", "5. If something breaks, contact the landlord at once.")
                ]
            )
        ]
    )

    static func contract(_ state: VillageState) -> VillagePaper {
        let apartment = state.apartment ?? .a
        let rent = state.rent > 0 ? state.rent : apartment.listedRent
        let deposit = state.deposit > 0 ? state.deposit : rent
        let year = state.leaseMonths >= 12
        let landlord = apartment == .a ? "王叔" : "林女士"
        let landlordEnglish = apartment == .a ? "Uncle Wang" : "Ms. Lin"

        return VillagePaper(
            title: "租房合同",
            titleEnglish: "Rental contract",
            sheets: [
                VillagePaper.Sheet(
                    heading: "\(apartment.name) · \(apartment.address)",
                    headingEnglish: "Apartment \(apartment == .a ? "A" : "B") · \(apartment.addressEnglish)",
                    rows: [
                        row("房东：\(landlord)", "Landlord: \(landlordEnglish)"),
                        row("房客：你", "Tenant: you"),
                        row("地址：\(apartment.address)", "Address: \(apartment.addressEnglish)"),
                        row("租期：\(year ? "一年" : "半年")", "Lease term: \(year ? "one year" : "half a year")"),
                        row("房租：每月\(rent)元，每月一号付款", "Rent: \(rent) yuan a month, paid on the first of the month"),
                        row("押金：\(deposit)元，退租的时候还给房客", "Deposit: \(deposit) yuan, returned to the tenant when the lease ends"),
                        row("水电费：由房客付款", "Water and electricity: paid by the tenant"),
                        row("维修：空调、热水器等坏了，由房东负责维修", "Repairs: if the air conditioner, water heater and so on break, the landlord is responsible for repairing them"),
                        row("房客要保持公寓干净、安静", "The tenant must keep the apartment clean and quiet")
                    ]
                )
            ]
        )
    }
}
