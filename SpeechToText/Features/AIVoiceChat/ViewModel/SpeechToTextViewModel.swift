//
//  SpeechToTextViewModel.swift
//  SpeechToText
//
//  Created by legin098 on 10/10/24.
//

import Foundation
import SwiftUI
import AVFoundation

final class SpeechToTextViewModel: ObservableObject {
    @Published var transcript: String = ""
    @Published var isRecording = false
    @Published var errorMessage: String?
    var onUserSpeaking: ((String) -> Void)?
    private let speechToTextService: SpeechToTextService
    
    private var transcriptionTask: Task<Void, Never>?
    
    init(speechToTextService: SpeechToTextService) {
        self.speechToTextService = speechToTextService
        configureAudioSession()
    }
    
    private func configureAudioSession() {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.defaultToSpeaker, .allowBluetooth]
                )
                try session.setActive(true, options: .notifyOthersOnDeactivation)
            } catch {
                print(" Audio session error:", error)
            }
        }
    
    /// Starts the recording and transcription process.
    /// - Calls the service to authorize the use of voice recognition and begins transcription.
    /// - Updates the `transcript` variable with partial results as they are recognized.
    @MainActor
    func startRecording() {
        guard !isRecording else {
            return
        }
        
        isRecording = true
        
        transcriptionTask = _Concurrency.Task {
            while isRecording {
                do {
                    try await speechToTextService.authorize()
                    
                    let stream = speechToTextService.transcribe()
                    for try await partialResult in stream {
                        if !isRecording { break }
                        self.transcript = partialResult
                        onUserSpeaking?(partialResult)
                    }
                } catch {
                    self.errorMessage = error.localizedDescription
                    // Avoid tight retry loops on continuous failure
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
        }
    }
    
    /// Stops the recording and transcription process.
    /// - Ends the background task and resets the recording state.
    @MainActor
    func stopRecording() {
        guard isRecording else {
            return
        }
        isRecording = false
        transcriptionTask?.cancel()
        transcriptionTask = nil
        speechToTextService.stopTranscribing()
    }
    
    /// Clears the current transcript and resets the service's accumulated text.
    @MainActor
    func clearTranscript() {
        transcript = ""
        speechToTextService.resetTranscript()
    }
}
