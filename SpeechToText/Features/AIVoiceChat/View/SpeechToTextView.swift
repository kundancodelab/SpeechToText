import SwiftUI

struct SpeechToTextView: View {
    
    @StateObject private var speechVM = SpeechToTextViewModel(
        speechToTextService: SpeechToTextService()
    )
    
    @StateObject private var aiVM = AIResponseViewModel()
    @State private var silenceTimer: Timer?
    
    var body: some View {
        ZStack {
            
            // Background
            Color.black.ignoresSafeArea()
            
            VStack {
                
                header
                
                chatSection
                
                Spacer()
                
                recordButton
            }
        }
        .onAppear {
            speechVM.startRecording() // 🔥 START ONCE — mic runs forever
            
            speechVM.onUserSpeaking = { text in
                handleSpeech(text)
            }
            
            // ⏸️ When AI starts speaking → pause recognizer (prevents AI voice transcription)
            aiVM.onStartedSpeaking = {
                speechVM.pauseRecognition()
            }
            
            // ▶️ When AI finishes speaking → resume recognizer
            aiVM.onSpeechFinished = {
                speechVM.resumeRecognition()
            }
            
            // ⚡ BARGE-IN: loud audio detected while AI is speaking → user is talking
            speechVM.onBargeInDetected = {
                aiVM.stopSpeaking()         // Stop AI voice immediately
                speechVM.resumeRecognition() // Resume transcribing user's speech
            }
        }
    }
}

// MARK: - HEADER
extension SpeechToTextView {
    
    var header: some View {
        VStack(spacing: 16) {
            
            LottieAniView(fileName: "newAIVoice")
                .frame(width: 120, height: 120)
            
            Text("Voice Assistant")
                .font(.title2)
                .foregroundColor(.white)
        }
        .padding(.top)
    }
}

// MARK: - CHAT SECTION
extension SpeechToTextView {
    
    var chatSection: some View {
        ScrollViewReader { proxy in
            
            ScrollView {
                VStack(spacing: 12) {
                    
                    ForEach(aiVM.messages) { message in
                        ChatBubble(message: message)
                            .id(message.id)
                    }
                    
                    if aiVM.isLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Thinking...")
                                .foregroundColor(.white.opacity(0.7))
                            Spacer()
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.top)
            }
            .onChange(of: aiVM.messages.count) { _ in
                scrollToBottom(proxy: proxy)
            }
        }
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy) {
        guard let last = aiVM.messages.last else { return }
        withAnimation {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

// MARK: - RECORD BUTTON
extension SpeechToTextView {
    
    var recordButton: some View {
        HStack {
            LottieAniView(fileName: "voice")
                .frame(height: 120)
                .transition(.opacity)
            Spacer()
            Button(action: toggleRecord) {
                ZStack {
                    
                    Circle()
                        .fill(speechVM.isRecording ? Color.red : Color.blue)
                        .frame(width: 70, height: 70)
                    
                    Image(systemName: speechVM.isRecording ? "stop.fill" : "mic.fill")
                        .foregroundColor(.white)
                        .font(.title)
                }
            }
        }
       
        .padding(.bottom, 30)
    }
    
    private func toggleRecord() {
        if speechVM.isRecording {
            speechVM.stopRecording()
            aiVM.stopSpeaking()
        } else {
            speechVM.startRecording()
        }
    }
    
    private func handleSpeech(_ text: String) {
        
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > 3 else { return }
        
        // Reset silence timer on every new speech input
        silenceTimer?.invalidate()
        
        // After 1.2s of silence → user is done speaking → send to AI
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: false) { _ in
            if !cleaned.isEmpty {
                aiVM.sendSpeech(cleaned)
                speechVM.clearTranscript()
            }
        }
    }
}

// MARK: - VOICE OVERLAY
extension SpeechToTextView {
    
    var voiceOverlay: some View {
        VStack {
            Spacer()
            
            if speechVM.isRecording {
                LottieAniView(fileName: "voice")
                    .frame(height: 120)
                    .transition(.opacity)
                    .padding(.bottom, 120)
            }
        }
    }
}

// MARK: - CHAT BUBBLE COMPONENT
struct ChatBubble: View {
    
    let message: ChatMessage
    
    var body: some View {
        HStack {
            
            if message.isUser {
                Spacer()
                
                Text(message.text)
                    .padding(12)
                    .background(Color.blue.opacity(0.85))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .frame(maxWidth: 260, alignment: .trailing)
                
            } else {
                
                Text(message.text)
                    .padding(12)
                    .background(Color.white.opacity(0.1))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .frame(maxWidth: 260, alignment: .leading)
                
                Spacer()
            }
        }
        .padding(.horizontal)
    }
}
