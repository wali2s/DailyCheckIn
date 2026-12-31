//
//  JournalSpace.swift
//  DailyCheckIn
//
//  Created by Wahid on 10.08.26.
//

import Foundation
import SwiftUI

enum JournalSpace: String, CaseIterable, Codable, Identifiable, Hashable {
    case personal
    case professional
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .personal: return "Private"
        case .professional: return "Work"
        }
    }
    
    var subtitle : String {
        switch self {
        case .personal : return "Your personal daily life"
        case .professional: return "Your professional life"
        }
    }
    
    var localizedTitle: LocalizedStringKey {
        switch self {
        case .personal:
            return "Private"
        case .professional:
            return "Work"
        }
    }

    var localizedSubtitle: LocalizedStringKey {
        switch self {
        case .personal:
            return "Your personal daily life"
        case .professional:
            return "Your professional life"
        }
    }

    var localizedReflectionPrompt: LocalizedStringKey {
        switch self {
        case .personal:
            return "What gave you energy today?"
        case .professional:
            return "What was your biggest progress today?"
        }
    }
    
    var iconName: String {
        switch self {
        case .personal: return "house.fill"
        case .professional: return "briefcase.fill"
        }
    }
    
    var reflectionPrompt: String {
        switch self {
        case .personal:
            return "What gave you energy today?"
        case .professional:
            return "What was your biggest progress today?"
        }
    }
}
