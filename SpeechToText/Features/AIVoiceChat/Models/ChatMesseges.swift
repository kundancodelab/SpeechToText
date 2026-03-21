//
//  ChatMesseges.swift
//  SpeechToText
//
//  Created by User on 22/03/26.
//

import Foundation
struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
}
