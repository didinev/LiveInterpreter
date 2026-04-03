//
//  AudioSessionManager.swift
//  LiveInterpreter
//
//  Created by Dimitar on 1.04.26.
//

import AVFAudio

enum AudioSessionManager {
    
    static func configureForDuplex() throws {
        let session = AVAudioSession.sharedInstance()
        
        try session.setCategory(.playAndRecord,
                                mode: .voiceChat,
                                options: [.defaultToSpeaker])
        
        if session.isEchoCancelledInputAvailable {
            try session.setPrefersEchoCancelledInput(true)
        }
        
        try session.setActive(true)
    }
    
    static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false,
                                                       options: .notifyOthersOnDeactivation)
    }
}
