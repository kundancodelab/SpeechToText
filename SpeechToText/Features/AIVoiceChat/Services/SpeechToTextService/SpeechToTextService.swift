//
//  SpeechToTextService.swift
//  SpeechToText
//
//  Created by legin098 on 10/10/24.
//

import AVFoundation
import Foundation
import Speech

class SpeechToTextService: SpeechToTextServiceProtocol {
    private(set) var accumulatedText: String = ""
    
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer: SFSpeechRecognizer?
    
    /// Initializes a new instance of the speech recognition service with the provided locale identifier.
    /// - Parameter localeIdentifier: The locale identifier to use (defaults to the device's current locale).
    init(localeIdentifier: String = Locale.current.identifier) {
        self.recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier))
    }
    
    /// Requests permissions and verifies the availability of the speech recognizer.
    /// - Throws: `RecognizerError` if the recognizer is unavailable or if the necessary permissions are not granted.
    func authorize() async throws {
        guard let recognizer = self.recognizer else {
            throw RecognizerError.recognizerUnavailable
        }
        
        let hasAuthorization = await SFSpeechRecognizer.hasAuthorizationToRecognize()
        guard hasAuthorization else {
            throw RecognizerError.notAuthorizedToRecognize
        }
        
        let hasRecordPermission = await AVAudioSession.sharedInstance().hasPermissionToRecord()
        guard hasRecordPermission else {
            throw RecognizerError.notPermittedToRecord
        }
        
        if !recognizer.isAvailable {
            throw RecognizerError.recognizerUnavailable
        }
    }
    
    deinit {
        reset()
    }
    
    /// Starts the speech-to-text transcription process.
    /// - Returns: An `AsyncThrowingStream` that emits strings of transcribed text.
    @MainActor
    func transcribe() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    try self.setupAudioEngineIfNeeded()
                    
                    let newRequest = SFSpeechAudioBufferRecognitionRequest()
                    newRequest.addsPunctuation = true
                    newRequest.taskHint = .dictation
                    newRequest.shouldReportPartialResults = true
                    self.request = newRequest
                    
                    guard let recognizer = self.recognizer else {
                        throw RecognizerError.recognizerUnavailable
                    }
                    
                    self.task = recognizer.recognitionTask(with: newRequest) { [weak self] result, error in
                        guard let self = self else { return }
                        
                        if let error = error {
                            continuation.finish(throwing: error)
                            self.endCurrentRequest()
                            return
                        }
                        
                        if let result = result {
                            let newText = result.bestTranscription.formattedString
                            continuation.yield(self.accumulatedText + newText)
                            
                            if result.speechRecognitionMetadata != nil {
                                self.accumulatedText += newText + " "
                            }
                            
                            if result.isFinal {
                                continuation.finish()
                                self.endCurrentRequest()
                            }
                        }
                    }
                } catch {
                    continuation.finish(throwing: error)
                    self.endCurrentRequest()
                }
            }
        }
    }
    
    /// Stops the internal request without stopping the engine
    private func endCurrentRequest() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        accumulatedText = ""
    }
    
    /// Completely stops all transcription and releases the audio engine.
    func stopTranscribing() {
        reset()
    }
    
    /// Resets and releases all resources, including the audio engine.
    func reset() {
        endCurrentRequest()
        if let engine = audioEngine {
             engine.inputNode.removeTap(onBus: 0)
             engine.stop()
        }
        audioEngine = nil
    }
    
    /// Clears the accumulated transcript text without stopping the engine
    func resetTranscript() {
        endCurrentRequest()
    }
    
    /// Prepares the audio engine only once
    private func setupAudioEngineIfNeeded() throws {
        if let engine = audioEngine, engine.isRunning { return }
        
        let engine = AVAudioEngine()
        audioEngine = engine
        
        let inputNode = engine.inputNode
        // NOTE: Do NOT use setVoiceProcessingEnabled(true) here.
        // It activates a VPIO audio unit that conflicts with AVSpeechSynthesizer,
        // causing thousands of "render err: -1" errors. The .voiceChat audio session
        // mode already provides session-level echo cancellation.
        
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            guard buffer.frameLength > 0 else { return } // 🔥 Fix AVAudioBuffer crash
            self?.request?.append(buffer)
        }
        
        engine.prepare()
        try engine.start()
    }
}

