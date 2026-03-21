//
//  SpeechToTextView.swift
//  SpeechToText
//
//  Created by legin098 on 10/10/24.
//

import SwiftUI

struct SpeechToTextView: View {
    @StateObject private var viewModel = SpeechToTextViewModel(speechToTextService: SpeechToTextService())
    
    var body: some View {
        VStack(spacing: Layout.Container.spacing) {
            LottieAniView(fileName: "newAIVoice")
                .frame(width: 150, height: 150)
            Spacer()
            if viewModel.isRecording {
                LottieAniView(fileName: "voice")
                    .frame(width: 250, height: 120)
            }
          
            Text("Speech To Text")
                .font(.title2)
            
            ScrollView {
                Text(viewModel.transcript)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: Layout.ScrollContainer.height)
            .border(Layout.ScrollContainer.borderColor, width: Layout.ScrollContainer.borderWidth)
            .padding()
            
            Button(action: toggleRecord) {
                HStack {
                    Image(systemName: viewModel.isRecording ? "stop.fill" : "mic.fill")
                    Text(viewModel.isRecording ? "Stop" : "Start")
                }
            }
            .padding()
            .background(
                viewModel.isRecording ? Layout.RecordButton.stopRecordingColor : Layout.RecordButton.startRecordingColor
            )
            .cornerRadius(Layout.RecordButton.cornerRadius)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
        .background(Layout.Container.background)
        .foregroundStyle(Layout.Container.fontColor)
    }
    
    private func toggleRecord() {
        if viewModel.isRecording {
            viewModel.stopRecording()
        } else {
            viewModel.startRecording()
        }
    }
}

#Preview {
    SpeechToTextView()
}
