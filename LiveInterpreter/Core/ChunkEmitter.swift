//
//  ChunkEmitter.swift
//  LiveInterpreter
//
//  Created by Dimitar on 2.04.26.
//

import Foundation

struct TranslationChunk: Sendable {
    let id: Int
    let text: String
}

@MainActor
protocol ChunkEmitterProtocol {
    var stabilityDelay: TimeInterval { get set }
    var onChunkEmitted: ((TranslationChunk) -> Void)? { get set }
    func processTranscript(_ fullText: String, isFinal: Bool)
    func resetSession()
    func reset()
}

@MainActor
final class ChunkEmitter: ChunkEmitterProtocol {
    var stabilityDelay: TimeInterval = 1.5
    
    var onChunkEmitted: ((TranslationChunk) -> Void)?
    
    private var emittedTranscript = ""
    private var latestTranscript = ""
    private var stabilityTimer: Task<Void, Never>?
    private var nextChunkID = 0
    private var lastEmissionDate: Date = .distantPast
    
    deinit {
        stabilityTimer?.cancel()
    }
    
    func processTranscript(_ fullText: String,
                           isFinal: Bool) {
        latestTranscript = fullText
        
        if isFinal {
            stabilityTimer?.cancel()
            stabilityTimer = nil
            emitLatestSuffixIfNeeded()
            resetSessionState()
            return
        }
        
        guard !latestTranscript.isEmpty else { return }
        scheduleStabilityEmission()
    }
    
    func resetSession() {
        stabilityTimer?.cancel()
        stabilityTimer = nil
        resetSessionState()
    }
    
    func reset() {
        resetSession()
        nextChunkID = 0
    }
    
    private func scheduleStabilityEmission() {
        if latestTranscript == emittedTranscript {
            if Date.now.timeIntervalSince(lastEmissionDate) > stabilityDelay {
                emittedTranscript = ""
            }
            return
        }
        
        stabilityTimer?.cancel()
        
        stabilityTimer = Task { @MainActor [weak self, stabilityDelay] in
            do {
                try await Task.sleep(for: .seconds(stabilityDelay))
                self?.emitLatestSuffixIfNeeded()
            } catch {}
        }
    }

    private func emitLatestSuffixIfNeeded() {
        guard !latestTranscript.isEmpty else { return }

        if !latestTranscript.hasPrefix(emittedTranscript) {
            emittedTranscript = ""
        }

        let textToEmit = String(latestTranscript.dropFirst(emittedTranscript.count))
            .trimmingCharacters(in: .whitespaces)
        
        guard !textToEmit.isEmpty else { return }
        
        let chunk = TranslationChunk(id: nextChunkID,
                                     text: textToEmit)
        nextChunkID += 1
        emittedTranscript = latestTranscript
        lastEmissionDate = .now

        onChunkEmitted?(chunk)
    }
    
    private func resetSessionState() {
        emittedTranscript = ""
        latestTranscript = ""
    }
}
