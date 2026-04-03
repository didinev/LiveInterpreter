//
//  PlaybackQueue.swift
//  LiveInterpreter
//
//  Created by Dimitar on 2.04.26.
//

import AVFAudio

@MainActor
protocol PlaybackQueueProtocol {
    var isMuted: Bool { get set }
    func enqueue(text: String, language: String)
    func stopAll()
}

@MainActor
final class PlaybackQueue: PlaybackQueueProtocol {
    private let synthesizer = AVSpeechSynthesizer()
    
    var isMuted = false {
        didSet {
            if isMuted {
                synthesizer.stopSpeaking(at: .immediate)
            }
        }
    }
    
    func enqueue(text: String,
                 language: String) {
        guard !isMuted else { return }
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.preUtteranceDelay = 0.1
        utterance.postUtteranceDelay = 0.1
        
        synthesizer.speak(utterance)
    }
    
    func stopAll() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
