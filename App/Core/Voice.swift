import AVFoundation
import Speech

/// Records voice notes and, where iOS supports it offline, turns them into text.
@MainActor
final class VoiceRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    private var recorder: AVAudioRecorder?
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("recording.m4a")

    func start() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
            try AVAudioSession.sharedInstance().setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 22_050, AVNumberOfChannelsKey: 1,
            ])
            guard recorder.record() else { return false }
            self.recorder = recorder
            isRecording = true
            return true
        } catch { return false }
    }

    /// Returns the recorded audio and removes the clear temporary file.
    func stop() -> Data? {
        recorder?.stop()
        recorder = nil
        isRecording = false
        defer { try? FileManager.default.removeItem(at: url) }
        return try? Data(contentsOf: url)
    }
}

enum Transcriber {
    /// On-device recognition only. iOS has no Tajik recognizer, so this is Russian.
    static var isSupported: Bool {
        SFSpeechRecognizer(locale: Locale(identifier: "ru_RU"))?.supportsOnDeviceRecognition == true
    }

    static func russianText(from url: URL) async -> String? {
        let status = await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0) }
        }
        guard status == .authorized, let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ru_RU")),
              recognizer.supportsOnDeviceRecognition else { return nil }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        return await withCheckedContinuation { done in
            var finished = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !finished, error != nil || result?.isFinal == true else { return }
                finished = true
                done.resume(returning: result?.bestTranscription.formattedString)
            }
        }
    }
}
