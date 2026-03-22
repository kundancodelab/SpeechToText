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
    
    /// Fired when loud audio is detected while recognizer is paused (barge-in signal)
    var onLoudAudioDetected: (() -> Void)?
    
    /// Whether we're monitoring for barge-in (recognizer paused, engine running)
    private var isMonitoringForBargeIn = false
    
    /// Audio level threshold for barge-in detection (dB)
    /// -25 dB is high enough to ignore speaker bleed/echo but catch real human voice
    private let bargeInThreshold: Float = -25.0
    
    /// Debounce: require consecutive loud frames before triggering barge-in
    /// 6 frames ≈ 140ms of sustained loud audio at 1024 buffer / 44.1kHz
    private var consecutiveLoudFrames: Int = 0
    private let requiredLoudFrames: Int = 6
    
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
                    self.isMonitoringForBargeIn = false
                    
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
    
    /// Pauses the recognizer but keeps the audio engine running.
    /// Starts barge-in monitoring after a 1.5s delay (lets echo cancellation calibrate).
    func pauseRecognition() {
        endCurrentRequest()
        isMonitoringForBargeIn = false
        consecutiveLoudFrames = 0
        
        // 🔥 DELAY: Wait 1.5s before listening for barge-in.
        // This prevents the AI's own TTS voice from immediately triggering barge-in.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self else { return }
            // Only start monitoring if we're still paused (no active request)
            if self.request == nil {
                self.isMonitoringForBargeIn = true
            }
        }
    }
    
    /// Stops barge-in monitoring (called before resuming recognition)
    func stopBargeInMonitoring() {
        isMonitoringForBargeIn = false
        consecutiveLoudFrames = 0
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
        isMonitoringForBargeIn = false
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
        // causing thousands of "render err: -1" errors.
        
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            guard let self = self else { return }
            guard buffer.frameLength > 0 else { return }
            
            // If we have an active recognition request, feed it audio
            if self.request != nil {
                self.request?.append(buffer)
            }
            
            // If monitoring for barge-in (recognizer paused), check audio levels
            if self.isMonitoringForBargeIn {
                let db = self.calculateAudioLevel(buffer: buffer)
                
                if db > self.bargeInThreshold {
                    self.consecutiveLoudFrames += 1
                    
                    if self.consecutiveLoudFrames >= self.requiredLoudFrames {
                        self.isMonitoringForBargeIn = false
                        self.consecutiveLoudFrames = 0
                        DispatchQueue.main.async {
                            self.onLoudAudioDetected?()
                        }
                    }
                } else {
                    self.consecutiveLoudFrames = 0
                }
            }
        }
        
        engine.prepare()
        try engine.start()
    }
    
    /// Calculate RMS audio level in dB from a buffer
    private func calculateAudioLevel(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return -160 }
        let frameLength = Int(buffer.frameLength)
        
        var sum: Float = 0
        for i in 0..<frameLength {
            sum += channelData[i] * channelData[i]
        }
        
        let rms = sqrtf(sum / Float(frameLength))
        return 20 * log10f(max(rms, 1e-6))
    }
}


