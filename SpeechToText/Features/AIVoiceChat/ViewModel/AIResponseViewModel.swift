//
//  AIGeminiViewModel.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//

import Foundation
import  Combine

class AIResponseViewModel: ObservableObject {
    
    @Published var messages: [ChatMessage] = []
    @Published var isLoading: Bool = false
    @Published var isProcessing = false
    private let ttsService: TextToSpeechServiceProtocol
    private let service: SpeechToResponseByGeiminiServicesPr
    
    init(
        service: SpeechToResponseByGeiminiServicesPr = SpeechToResponseByGeiminiServicesPrImp(),
        ttsService: TextToSpeechServiceProtocol = TextToSpeechService()
    ) {
        self.service = service
        self.ttsService = ttsService
    }
    /*
     func sendSpeech(_ speech: String) {
     let userMessage = ChatMessage(text: speech, isUser: true)
     messages.append(userMessage)
     
     isLoading = true
     
     service.sendSpeechToText(speech: speech) { [weak self] result in
     guard let self = self else { return }
     
     DispatchQueue.main.async {
     self.isLoading = false
     
     switch result {
     case .success(let response):
     let text = response.candidates.first?.content.parts.first?.text ?? "No response"
     
     let aiMessage = ChatMessage(text: text, isUser: false)
     self.messages.append(aiMessage)
     
     case .failure(let error):
     let errorMessage = ChatMessage(text: error.localizedDescription, isUser: false)
     self.messages.append(errorMessage)
     }
     }
     }
     }
     */
    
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
                    
                    // 🔥 SPEAK RESPONSE
                    self.ttsService.speak(text)
                    
                case .failure(let error):
                    let errorText = error.localizedDescription
                    self.messages.append(ChatMessage(text: errorText, isUser: false))
                    
                    self.ttsService.speak("Something went wrong")
                }
            }
        }
    }

    func stopSpeaking() {
        ttsService.stop()
    }
   
   
}
