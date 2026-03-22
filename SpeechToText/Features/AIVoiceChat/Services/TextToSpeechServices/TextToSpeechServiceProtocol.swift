//
//  TextToSpeechServiceProtocol.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//



import AVFoundation

protocol TextToSpeechServiceProtocol {
    func speak(_ text: String)
    func stop()
}

final class TextToSpeechService: NSObject, TextToSpeechServiceProtocol {
    
    private let synthesizer = AVSpeechSynthesizer()
    
    func speak(_ text: String) {
            
            let session = AVAudioSession.sharedInstance()
            
            do {
                try session.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.defaultToSpeaker, .duckOthers]
                )
                try session.setActive(true)
            } catch {
                print("❌ Audio session error:", error)
            }
            
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = 0.5
            
            synthesizer.speak(utterance)
        }
    
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
