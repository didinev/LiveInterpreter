//
//  InterpreterLanguage.swift
//  LiveInterpreter
//
//  Created by Dimitar on 1.04.26.
//

import Foundation

enum InterpreterLanguage: String, CaseIterable {
    case german = "de"
    case english = "en"
    
    var displayName: String {
        switch self {
        case .german: return "German"
        case .english: return "English"
        }
    }
    
    var locale: Locale {
        Locale(identifier: rawValue)
    }
    
    var localeLanguage: Locale.Language {
        Locale.Language(identifier: rawValue)
    }
    
    var ttsLanguageCode: String {
        switch self {
        case .german: return "de-DE"
        case .english: return "en-US"
        }
    }
}
