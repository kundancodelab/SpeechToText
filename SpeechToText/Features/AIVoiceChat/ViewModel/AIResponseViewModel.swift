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
    
    private let service: SpeechToResponseByGeiminiServicesPr
    
    init(service: SpeechToResponseByGeiminiServicesPr = SpeechToResponseByGeiminiServicesPrImp()) {
        self.service = service
    }
    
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
}
