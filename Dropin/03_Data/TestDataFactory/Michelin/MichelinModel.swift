//
//  MichelinModel.swift
//  Dropin
//
//  Created by baptiste sansierra on 16/12/26.
//

#if DEBUG

import Foundation

struct MichelinPlace {
    
    let name: String
    let address: String
    let location: String
    let price: String
    let cuisine: String
    let longitude: Double
    let latitude: Double
    let phoneNumber: String
    let url: String
    let websiteUrl: String
    let award: String
    let greenStar: Int
    let facilitiesAndServices: [String]
    let description: String

    init(name: String,
         address: String,
         location: String,
         price: String,
         cuisine: String,
         longitude: Double,
         latitude: Double,
         phoneNumber: String,
         url: String,
         websiteUrl: String,
         award: String,
         greenStar: Int,
         facilitiesAndServices: [String],
         description: String) {
        self.name = name
        self.address = address
        self.location = location
        self.price = price
        self.cuisine = cuisine
        self.longitude = longitude
        self.latitude = latitude
        self.phoneNumber = phoneNumber
        self.url = url
        self.websiteUrl = websiteUrl
        self.award = award
        self.greenStar = greenStar
        self.facilitiesAndServices = facilitiesAndServices
        self.description = description
    }
}

#endif
