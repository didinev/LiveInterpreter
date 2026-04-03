//
//  SpeechRecognitionHandler.swift
//  LiveInterpreter
//
//  Created by Dimitar on 2.04.26.
//

import AVFAudio
import Speech

@MainActor
protocol SpeechRecognitionHandlerProtocol: AnyObject {
    var onTranscriptUpdate: ((_ text: String, _ isFinal: Bool) -> Void)? { get set }
    var onWillRestart: (() -> Void)? { get set }
    func requestAuthorization() async -> Bool
    func start()
    func stop()
    func updateLocale(_ locale: Locale)
}

@MainActor
final class SpeechRecognitionHandler: SpeechRecognitionHandlerProtocol {
    private var isRunning = false
    
    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var locale: Locale
    
    var onTranscriptUpdate: ((_ text: String, _ isFinal: Bool) -> Void)?
    var onWillRestart: (() -> Void)?
    
    private var isRestarting = false
    private var taskGeneration = 0
    
    init(locale: Locale) {
        self.locale = locale
        self.speechRecognizer = SFSpeechRecognizer(locale: locale)
    }
    
    func updateLocale(_ locale: Locale) {
        let wasRunning = isRunning
        if wasRunning { stop() }
        self.locale = locale
        self.speechRecognizer = SFSpeechRecognizer(locale: locale)
        if wasRunning { start() }
    }
    
    func requestAuthorization() async -> Bool {
        await Self.requestSpeechAuthorization()
    }
    
    private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
    
    func start() {
        guard !isRunning else { return }
        guard let speechRecognizer, speechRecognizer.isAvailable else { return }
        
        let inputNode = audioEngine.inputNode
        
        do {
            try inputNode.setVoiceProcessingEnabled(true)
        } catch {
            print("Voice processing unavailable: \(error)")
        }
        
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0,
                             bufferSize: 1024,
                             format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }
        
        do {
            try audioEngine.start()
        } catch {
            print("Audio engine failed to start: \(error)")
            inputNode.removeTap(onBus: 0)
            return
        }
        
        isRunning = true
        startRecognitionTask()
    }
    
    func stop() {
        isRunning = false
        isRestarting = false
        
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
    }
    
    private func startRecognitionTask() {
        guard isRunning, let speechRecognizer, speechRecognizer.isAvailable else { return }
        
        taskGeneration += 1
        let expectedGeneration = taskGeneration
        isRestarting = false
        
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        
        if speechRecognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        
        self.recognitionRequest = request
        
        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.isRunning else { return }
                guard expectedGeneration == self.taskGeneration else { return }
                
                if let result {
                    let text = result.bestTranscription.formattedString
                    self.onTranscriptUpdate?(text, result.isFinal)
                    
                    if result.isFinal {
                        self.scheduleRestart()
                    }
                }
                
                if error != nil {
                    self.scheduleRestart()
                }
            }
        }
    }
    
    private func scheduleRestart() {
        guard isRunning, !isRestarting else { return }
        
        isRestarting = true
        onWillRestart?()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.isRunning else { return }
            self.startRecognitionTask()
        }
    }
}
