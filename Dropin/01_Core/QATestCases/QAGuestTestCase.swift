//
//  QAGuestTestCase.swift
//  Dropin
//
//  Created by baptiste sansierra on 11/12/26.
//

#if DEBUG

import Foundation
import SwiftData
import CoreLocation

@MainActor
struct QAGuestTestCase: QATestCase {
    
    var appContainer: AppContainer
    var modelContext: ModelContext

    init(appContainer: AppContainer, modelContext: ModelContext) {
        self.appContainer = appContainer
        self.modelContext = modelContext
    }

    func launch() async {
        appContainer.ignoreSession()
        await appContainer.enterGuestMode()
        try! clearDatabase()
        try! populateDatabase()
    }
    
    private func clearDatabase() throws {
        for item in try! modelContext.fetch(FetchDescriptor<PlaceRecord>()) { modelContext.delete(item) }
        for item in try! modelContext.fetch(FetchDescriptor<TagRecord>()) { modelContext.delete(item) }
        for item in try! modelContext.fetch(FetchDescriptor<CategoryRecord>()) { modelContext.delete(item) }
        for item in try! modelContext.fetch(FetchDescriptor<PlaceImageRecord>()) { modelContext.delete(item) }
        for item in try! modelContext.fetch(FetchDescriptor<ProfileRecord>()) { modelContext.delete(item) }
        try modelContext.save()
    }
    
    private func populateDatabase() throws {
        let c1 = CategoryRecord(identifier: UUID(), spaceId: Space.mainId, name: "Restaurant", color: "9944AA", icon: .sf("fork.knife.circle"))
        let c2 = CategoryRecord(identifier: UUID(), spaceId: Space.mainId, name: "unused_category", color: "CC22AA", icon: .sf("wineglass"))
        modelContext.insert(c1)
        modelContext.insert(c2)

        let t1 = TagRecord(identifier: UUID(), spaceId: Space.mainId, name: "To see", color: "9944AA")
        let t2 = TagRecord(identifier: UUID(), spaceId: Space.mainId, name: "unused_tag", color: "3388CC")
        modelContext.insert(t1)
        modelContext.insert(t2)

        let l1 = CLLocationCoordinate2D.barcelona.randomAround()
        let l2 = CLLocationCoordinate2D.barcelona.randomAround()
        let l3 = CLLocationCoordinate2D.barcelona.randomAround()
        let p1 = PlaceRecord(identifier: UUID(),
                             spaceId: Space.mainId,
                             name: "OneTag_NoCat",
                             latitude: l1.latitude,
                             longitude: l1.longitude)
        let p2 = PlaceRecord(identifier: UUID(),
                             spaceId: Space.mainId,
                             name: "OneTag_OneCat",
                             latitude: l2.latitude,
                             longitude: l2.longitude)
        let p3 = PlaceRecord(identifier: UUID(),
                             spaceId: Space.mainId,
                             name: "NoTag_NoCat",
                             latitude: l3.latitude,
                             longitude: l3.longitude)
        modelContext.insert(p1)
        modelContext.insert(p2)
        modelContext.insert(p3)
        
        p1.tags = [t1]
        p2.tags = [t1]
        p2.category = c1

        try modelContext.save()
    }
}

#endif
