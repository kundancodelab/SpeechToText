//
//  asdf.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//

import Foundation

struct GeminiRequest: Codable {
    let contents: [Content]
    
    struct Content: Codable {
        let parts: [Part]
    }
    
    struct Part: Codable {
        let text: String
    }
}

struct SpeechToTextResponseDM: Codable {
    let candidates: [Candidate]
    
    struct Candidate: Codable {
        let content: Content
        
        struct Content: Codable {
            let parts: [Part]
            
            struct Part: Codable {
                let text: String
            }
        }
    }
}
