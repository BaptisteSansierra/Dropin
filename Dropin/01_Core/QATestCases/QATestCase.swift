//
//  QATestCase.swift
//  Dropin
//
//  Created by baptiste sansierra on 11/12/26.
//

#if DEBUG

import Foundation
import SwiftData

@MainActor
protocol QATestCase {
    
    var appContainer: AppContainer { get }
    var modelContext: ModelContext { get }
    
    init(appContainer: AppContainer, modelContext: ModelContext)

    func launch() async
}

#endif 
