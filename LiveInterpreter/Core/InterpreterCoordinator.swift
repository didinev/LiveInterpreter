//
//  InterpreterCoordinator.swift
//  LiveInterpreter
//
//  Created by Dimitar on 1.04.26.
//

import Foundation
import Translation

@Observable
@MainActor
final class InterpreterCoordinator {
    
    var isRunning = false
    var sourceTranscript = ""
    var translatedTranscript = ""
    
    var sourceLanguage: InterpreterLanguage = .english {
        didSet {
            guard oldValue != sourceLanguage else { return }
            recognitionHandler.updateLocale(sourceLanguage.locale)
        }
    }
    
    var targetLanguage: InterpreterLanguage {
        sourceLanguage == .english ? .german : .english
    }
    
    var isMuted = false {
        didSet { playbackQueue.isMuted = isMuted }
    }
    
    var statusMessage = "Ready"
    
    private var chunkEmitter: ChunkEmitterProtocol
    private var playbackQueue: PlaybackQueueProtocol
    private var recognitionHandler: SpeechRecognitionHandlerProtocol
    private let translationService: TranslationServiceProtocol
    
    private var completedSessionTranscripts: [String] = []
    private var pendingTranslations: [Int: String] = [:]
    private var nextPlaybackChunkID = 0
    private var pipelineGeneration = 0
    
    init(chunkEmitter: ChunkEmitterProtocol,
         playbackQueue: PlaybackQueueProtocol,
         recognitionHandler: SpeechRecognitionHandlerProtocol,
         translationService: TranslationServiceProtocol) {
        
        self.chunkEmitter = chunkEmitter
        self.playbackQueue = playbackQueue
        self.recognitionHandler = recognitionHandler
        self.translationService = translationService
    }
    
    func start() async {
        guard !isRunning else { return }
        
        let authorized = await recognitionHandler.requestAuthorization()
        
        guard authorized else {
            statusMessage = "Speech recognition not authorized"
            return
        }
        
        do {
            try AudioSessionManager.configureForDuplex()
        } catch {
            statusMessage = "Audio session error: \(error.localizedDescription)"
            return
        }
        
        sourceTranscript = ""
        translatedTranscript = ""
        completedSessionTranscripts = []
        pendingTranslations = [:]
        nextPlaybackChunkID = 0
        pipelineGeneration += 1
        chunkEmitter.reset()
        
        recognitionHandler.onTranscriptUpdate = { [weak self] text, isFinal in
            Task { @MainActor [weak self] in
                self?.handleTranscriptUpdate(text,
                                             isFinal: isFinal)
            }
        }
        
        chunkEmitter.onChunkEmitted = { [weak self] chunk in
            guard let self else { return }
            let generation = self.pipelineGeneration
            Task { @MainActor [weak self] in
                await self?.translateChunk(chunk,
                                           generation: generation)
            }
        }
        
        recognitionHandler.onWillRestart = { [weak self] in
            Task { @MainActor [weak self] in
                self?.chunkEmitter.resetSession()
            }
        }
        
        recognitionHandler.start()
        isRunning = true
        statusMessage = "Listening..."
    }
    
    func stop() {
        guard isRunning else { return }
        
        isRunning = false
        pipelineGeneration += 1
        recognitionHandler.stop()
        playbackQueue.stopAll()
        chunkEmitter.reset()
        chunkEmitter.onChunkEmitted = nil
        pendingTranslations.removeAll()
        nextPlaybackChunkID = 0
        translationService.setSession(nil)
        statusMessage = "Stopped"
        AudioSessionManager.deactivate()
    }
    
    func swapLanguages() {
        sourceLanguage = (sourceLanguage == .english) ? .german : .english
    }
    
    func maintainTranslationSession(_ session: TranslationSession) async {
        translationService.setSession(session)
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(60))
            } catch {
                break
            }
        }
        translationService.setSession(nil)
    }
    
    private func translateChunk(_ chunk: TranslationChunk,
                                generation: Int) async {
        
        guard isRunning, generation == pipelineGeneration else { return }
        
        do {
            let translated = try await translationService.translate(chunk.text)
            guard isRunning, generation == pipelineGeneration else { return }
            pendingTranslations[chunk.id] = translated
            flushTranslatedChunksIfPossible()
        } catch {
            print("Translation error for chunk \(chunk.id): \(error)")
            
            guard isRunning, generation == pipelineGeneration else { return }
            
            pendingTranslations[chunk.id] = ""
            flushTranslatedChunksIfPossible()
        }
    }
    
    private func flushTranslatedChunksIfPossible() {
        
        while let translated = pendingTranslations.removeValue(forKey: nextPlaybackChunkID) {
            if !translated.isEmpty {
                translatedTranscript += (translatedTranscript.isEmpty ? "" : "\n") + translated
                playbackQueue.enqueue(text: translated,
                                      language: targetLanguage.ttsLanguageCode)
            }
            nextPlaybackChunkID += 1
        }
    }
    
    private func handleTranscriptUpdate(_ text: String,
                                        isFinal: Bool) {
        
        let allPrevious = completedSessionTranscripts.joined(separator: " ")
        sourceTranscript = allPrevious.isEmpty ? text : allPrevious + " " + text
        
        chunkEmitter.processTranscript(text,
                                       isFinal: isFinal)
        
        if isFinal && !text.isEmpty {
            completedSessionTranscripts.append(text)
        }
    }
}
