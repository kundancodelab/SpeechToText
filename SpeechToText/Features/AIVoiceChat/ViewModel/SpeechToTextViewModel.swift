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
    @Published var isPaused = false
    @Published var errorMessage: String?
    var onUserSpeaking: ((String) -> Void)?
    
    /// Fired when loud audio is detected while recognition is paused (barge-in signal)
    var onBargeInDetected: (() -> Void)?
    
    private let speechToTextService: SpeechToTextService
    private var transcriptionTask: Task<Void, Never>?
    
    init(speechToTextService: SpeechToTextService) {
        self.speechToTextService = speechToTextService
        configureAudioSession()
        
        // Wire up barge-in detection from audio service
        speechToTextService.onLoudAudioDetected = { [weak self] in
            self?.onBargeInDetected?()
        }
    }
    
    private func configureAudioSession() {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.defaultToSpeaker, .allowBluetooth, .duckOthers, .interruptSpokenAudioAndMixWithOthers]
                )
                try session.setActive(true, options: .notifyOthersOnDeactivation)
            } catch {
                print(" Audio session error:", error)
            }
        }
    
    /// Starts the recording and transcription process.
    @MainActor
    func startRecording() {
        guard !isRecording else { return }
        
        isRecording = true
        isPaused = false
        
        transcriptionTask = _Concurrency.Task {
            while isRecording {
                // ⏸️ If paused (AI speaking), wait until resumed
                if isPaused {
                    try? await Task.sleep(nanoseconds: 200_000_000) // 200ms
                    continue
                }
                
                do {
                    try await speechToTextService.authorize()
                    
                    let stream = speechToTextService.transcribe()
                    for try await partialResult in stream {
                        if !isRecording || isPaused { break }
                        self.transcript = partialResult
                        onUserSpeaking?(partialResult)
                    }
                } catch {
                    self.errorMessage = error.localizedDescription
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
        }
    }
    
    /// Pauses speech recognition (stops transcribing but keeps mic active for barge-in)
    @MainActor
    func pauseRecognition() {
        isPaused = true
        speechToTextService.pauseRecognition()
    }
    
    /// Resumes speech recognition after AI finishes speaking or barge-in
    @MainActor
    func resumeRecognition() {
        transcript = ""
        speechToTextService.stopBargeInMonitoring()
        isPaused = false
        // The recording loop will automatically call transcribe() on next iteration
    }
    
    /// Stops the recording and transcription process.
    @MainActor
    func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        isPaused = false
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
