//
//  LongPressTip.swift
//  Dropin
//
//  Created by baptiste sansierra on 4/12/26.
//

// Legacy tip
#if false

import SwiftUI
import TipKit

struct LongPressTip: Tip {

    enum Context { case map, newPinSheet }

    var context: Context = .map

    var title: Text {
        Text("tip.long_press.title")
    }

    var message: Text? {
        switch context {
            case .map:
                Text("tip.long_press.body")
            case .newPinSheet:
                Text("tip.long_press.body.contextual")
        }
    }

    var image: Image? { Image(systemName: "lightbulb.max") }

    var rules: [Rule] {
        #Rule(Self.placeCreatedWithButton) { $0.donations.count >= 1 }
    }

    static let placeCreatedWithButton = Event(id: "placeCreatedWithButton")
}

#endif
