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
        stop() // stop previous speech
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.5
        utterance.pitchMultiplier = 1.0
        
        synthesizer.speak(utterance)
    }
    
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
