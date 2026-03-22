//
//  AIGeminiViewModel.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//

import Foundation
import Combine

class AIResponseViewModel: ObservableObject {
    
    @Published var messages: [ChatMessage] = []
    @Published var isLoading: Bool = false
    @Published var isProcessing = false
    @Published var isSpeaking = false
    
    private var ttsService: TextToSpeechServiceProtocol
    private let service: SpeechToResponseByGeiminiServicesPr
    
    /// Called when AI starts speaking (pause mic recognition)
    var onStartedSpeaking: (() -> Void)?
    
    /// Called when AI finishes speaking (resume mic recognition)
    var onSpeechFinished: (() -> Void)?
    
    init(
        service: SpeechToResponseByGeiminiServicesPr = SpeechToResponseByGeiminiServicesPrImp(),
        ttsService: TextToSpeechServiceProtocol = TextToSpeechService()
    ) {
        self.service = service
        self.ttsService = ttsService
        
        // Wire up TTS completion callback
        self.ttsService.onFinishedSpeaking = { [weak self] in
            guard let self = self else { return }
            self.isSpeaking = false
            self.isProcessing = false
            self.onSpeechFinished?()
        }
    }
    
    func sendSpeech(_ speech: String) {
        guard !isProcessing else { return }
        isProcessing = true
        isLoading = true
        
        let userMessage = ChatMessage(text: speech, isUser: true)
        messages.append(userMessage)
        
        service.sendSpeechToText(speech: speech) { [weak self] result in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.isLoading = false
                
                switch result {
                case .success(let response):
                    let text = response.candidates.first?.content.parts.first?.text ?? "No response"
                    
                    let aiMessage = ChatMessage(text: text, isUser: false)
                    self.messages.append(aiMessage)
                    
                    // 🔥 SPEAK RESPONSE — notify view to pause recognition first
                    self.isSpeaking = true
                    self.onStartedSpeaking?()
                    self.ttsService.speak(text)
                    
                case .failure(let error):
                    let errorText = error.localizedDescription
                    self.messages.append(ChatMessage(text: errorText, isUser: false))
                    
                    self.isSpeaking = true
                    self.onStartedSpeaking?()
                    self.ttsService.speak("You've reached your usage limit. I hope I was helpful so far. To continue using voice assistance, please upgrade to premium. It only takes a moment. I’ll be right here when you're back.")
                }
            }
        }
    }

    func stopSpeaking() {
        ttsService.stop()
        // Delegate callback will fire and reset isSpeaking/isProcessing
    }
}
