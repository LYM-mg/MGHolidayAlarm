//
//  AlarmWidgetBundle.swift
//  AlarmWidget
//
//  Created by Nicky on 2026/12/18.
//

import WidgetKit
import SwiftUI

@main
struct AlarmWidgetBundle: WidgetBundle {
    var body: some Widget {
        AlarmWidget()
        AlarmLiveActivity()
    }
}
