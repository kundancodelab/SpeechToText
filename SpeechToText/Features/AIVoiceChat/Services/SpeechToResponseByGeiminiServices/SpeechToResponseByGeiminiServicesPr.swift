//
//  SpeechToResponseByGeiminiServicesPr.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//

import Foundation
protocol SpeechToResponseByGeiminiServicesPr {
    func sendSpeechToText(speech: String, completion: @escaping (Result<SpeechToTextResponseDM, Error>) -> Void)
}

class SpeechToResponseByGeiminiServicesPrImp: SpeechToResponseByGeiminiServicesPr {
    
    private let apiKey = APIKeys.googleGeminiAPIKey
    
    func sendSpeechToText(
        speech: String,
        completion: @escaping (Result<SpeechToTextResponseDM, Error>) -> Void
    ) {
        
        let urlString = "https://generativelanguage.googleapis.com/v1/models/gemini-2.5-flash:generateContent?key=\(apiKey)"
        
        guard let url = URL(string: urlString) else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = GeminiRequest(
            contents: [
                .init(parts: [.init(text: speech)])
            ]
        )
        
        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            completion(.failure(error))
            return
        }
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "NoData", code: 0)))
                return
            }
            
            do {
                print("Raw Response: \(String(data: data, encoding: .utf8) ?? "nil")")
                let decoded = try JSONDecoder().decode(SpeechToTextResponseDM.self, from: data)
                DispatchQueue.main.async {
                    completion(.success(decoded))
                }
            } catch {
                print(String(data: data, encoding: .utf8) ?? "Invalid response")
                completion(.failure(error))
            }
            
        }.resume()
    }
}

