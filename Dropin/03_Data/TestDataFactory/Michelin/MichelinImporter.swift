//
//  MichelinImporter.swift
//  Dropin
//
//  Created by baptiste sansierra on 16/12/26.
//

#if DEBUG

import Foundation
import SwiftData
import Combine
import CoreLocation
import ContactFieldKit

@MainActor
class MichelinImporter {
    
    private var url: URL
    private var cancellables = Set<AnyCancellable>()
    private var items = [OpenDataItem]()
    private let placeRepository: PlaceRepository
    private let tagRepository: TagRepository
    private let categoryRepository: CategoryRepository
    private let generalRepository: GeneralRepository
    
    init(modelContext: ModelContext) throws {
        guard let url = URL(string: "https://raw.githubusercontent.com/ngshiheng/michelin-my-maps/refs/heads/main/data/michelin_my_maps.csv") else {
            throw URLError(.unknown)
        }
        self.url = url
        let spaceContext = SpaceContext()
        placeRepository = PlaceRepositoryImpl(modelContext: modelContext, spaceContext: spaceContext)
        tagRepository = TagRepositoryImpl(modelContext: modelContext, spaceContext: spaceContext)
        categoryRepository = CategoryRepositoryImpl(modelContext: modelContext, spaceContext: spaceContext)
        generalRepository = GeneralRepositoryImpl(modelContext: modelContext)
    }
    
    func load() async throws {
        try await fetchData()
    }

    func fetchData() async throws {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let content = String(data: data, encoding: .utf8) else { throw URLError(.cannotDecodeRawData) }
        let lines = content.split(separator: "\n")
        
        var cuisines: Set<String> = []
        var allFacilitiesAndServices: Set<String> = []
        var prices: Set<String> = []
        var awards: Set<String> = []
        var michPlaces: [MichelinPlace] = []

        for line in lines.enumerated() {
            if line.offset == 0 { continue }
            //guard let michelinPlace = MichelinPlace(String(line.element)) else { continue }
            
            let items = csvFields(line.element)
            guard items.count == 14 else {
                Log.debug("line \(line.offset)/\(lines.count) - wrong count(\(items.count)) : '\(line)'")
                continue
            }
            let name = items[0].removingSurroundingQuotes
            let address = items[1].removingSurroundingQuotes
            let location = items[2].removingSurroundingQuotes
            let price = items[3].removingSurroundingQuotes
            
            //if items[4].contains("contemporary") {
            //    Log.debug("ISSUE : \(name)")
            //}
            
            let cuisine = items[4].removingSurroundingQuotes
            guard let long = Double(items[5]) else {
                Log.debug("line \(line.offset)/\(lines.count) - longitude : '\(line)'")
                continue
            }
            guard let lat = Double(items[6]) else {
                Log.debug("line \(line.offset)/\(lines.count) - latitude : '\(line)'")
                continue
            }
            let longitude = long
            let latitude = lat
            let phoneNumber = items[7]
            let url = items[8]
            let websiteUrl = items[9]
            let award = items[10].removingSurroundingQuotes
            guard let gs = Int(items[11]) else {
                Log.debug("line \(line.offset)/\(lines.count) - greenStar : '\(line)'")
                continue
            }
            let greenStar = gs
            let facilitiesAndServices = items[12].removingSurroundingQuotes.split(separator: ",").map { String($0) }
            let description = items[13].removingSurroundingQuotes
            
            //for c in cuisine { cuisines.insert(c) }
            cuisines.insert(cuisine)
            for c in facilitiesAndServices { allFacilitiesAndServices.insert(c) }
            prices.insert(price)
            awards.insert(award)
            
            michPlaces.append(MichelinPlace(name: name,
                                            address: address,
                                            location: location,
                                            price: price,
                                            cuisine: cuisine,
                                            longitude: longitude,
                                            latitude: latitude,
                                            phoneNumber: phoneNumber,
                                            url: url,
                                            websiteUrl: websiteUrl,
                                            award: award,
                                            greenStar: greenStar,
                                            facilitiesAndServices: facilitiesAndServices,
                                            description: description))
        }
        
        
        Log.info("Prices : \(prices.sorted())")
        Log.info("Awards : \(awards.sorted())")
        Log.info("Cuisines : \(cuisines.sorted())")
        Log.info("Facilities : \(allFacilitiesAndServices.sorted())")
        
        // Create categories
        var categories: [String: Category] = [:]
        for award in awards {
            var color: String
            switch award {
                case "Selected Restaurants":
                    color = "#9E8C5F"
                case "Bib Gourmand":
                    color = "#9E7957"
                case "1 Star":
                    color = "#9E624F"
                case "2 Star":
                    color = "#9E4C47"
                case "3 Star":
                    color = "#9E3F50"
                default:
                    color = "#444444"
            }
            let c = Category(name: award, color: color, icon: Icon(rawValue: "sf:fork.knife")!)
            categories[award] = c
        }

        // Create tags
        var tags: [String: Tag] = [:]
        for price in prices {
            var color: String
            switch price {
                case "$": color = "#5D9E57"
                case "$$", "€€": color = "#579E91"
                case "$$$", "¥¥¥", "€€€": color = "#57739E"
                case "$$$$": color = "#7F579E"
                default:
                    color = "#444444"
            }
            let t = Tag(name: price, color: color)
            tags[price] = t
        }
        for cuisine in cuisines {
            let t = Tag(name: cuisine, color: ColorPalette.randomString())
            tags[cuisine] = t
        }
        for facility in allFacilitiesAndServices {
            let t = Tag(name: facility, color: ColorPalette.randomString())
            tags[facility] = t
        }
        
        // Create places
        var places: [Place] = []
        let now = Date()
        for mp in michPlaces {
            var placeTags = [Tag]()
            placeTags.append(tags[mp.price]!)
            placeTags.append(tags[mp.cuisine]!)
            placeTags.append(contentsOf: mp.facilitiesAndServices.map({ tags[$0]! }))

            let p = Place(id: UUID(),
                          name: mp.name,
                          coordinates: CLLocationCoordinate2D(latitude: mp.latitude, longitude: mp.longitude),
                          address: mp.address,
                          address2: nil,
                          tags: placeTags,
                          category: categories[mp.award],
                          icon: nil,
                          rating: nil,
                          phone: [ContactItem.phone(mp.phoneNumber).rawValue],
                          email: [],
                          url: [ContactItem.url(mp.url, label: .custom("Michelin")).rawValue,
                                ContactItem.url(mp.websiteUrl, label: .homepage).rawValue],
                          notes: mp.description,
                          createdAt: now,
                          updatedAt: now,
                          deletedAt: nil)
            places.append(p)
        }
        
        // Store
        for item in categories.values {
            try await categoryRepository.create(item, shouldSave: false)
        }
        Log.info("\(categories.count) categories created")
        for item in tags.values {
            try await tagRepository.create(item, shouldSave: false)
        }
        Log.info("\(tags.count) tags created")
        
        
        try await placeRepository.create(places)
        /*
        var i = 0
        for item in places {
            if i % 10 == 0 {
                Log.info("  - Place \(i)/\(places.count) created")
            }
            try await placeRepository.create(item, shouldSave: false)
            i += 1
        }
         */
        Log.info("\(places.count) places created")
        try await generalRepository.save()
        Log.info("-> All stored")
    }
    
    /// Splits one CSV row: commas inside "..." are kept, "" inside quotes is a literal "
    private func csvFields(_ line: some StringProtocol) -> [String] {
        var fields: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = line.makeIterator()
        while let c = iterator.next() {
            switch c {
                case "\"" where inQuotes:
                    // "" → escaped quote, otherwise the closing quote
                    if let next = iterator.next() {
                        if next == "\"" {
                            field.append("\"")
                        } else {
                            inQuotes = false
                            if next == "," { fields.append(field); field = "" } else { field.append(next) }
                        }
                    } else {
                        inQuotes = false
                    }
                case "\"":
                    inQuotes = true
                case "," where !inQuotes:
                    fields.append(field)
                    field = ""
                default:
                    field.append(c)
            }
        }
        fields.append(field)
        return fields
    }
}

#endif
