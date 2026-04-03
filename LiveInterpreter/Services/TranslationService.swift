//
//  TranslationService.swift
//  LiveInterpreter
//
//  Created by Dimitar on 2.04.26.
//

import Foundation
import Translation

@MainActor
protocol TranslationServiceProtocol {
    func setSession(_ session: TranslationSession?)
    func translate(_ text: String) async throws -> String
}

enum TranslationServiceError: LocalizedError {
    case sessionUnavailable
    
    var errorDescription: String? {
        switch self {
        case .sessionUnavailable:
            return "Translation session unavailable"
        }
    }
}

@MainActor
final class TranslationService: TranslationServiceProtocol {
    private var session: TranslationSession?
    
    func setSession(_ session: TranslationSession?) {
        self.session = session
    }
    
    func translate(_ text: String) async throws -> String {
        guard let session else {
            throw TranslationServiceError.sessionUnavailable
        }
        
        let response = try await session.translate(text)
        return response.targetText
    }
}
