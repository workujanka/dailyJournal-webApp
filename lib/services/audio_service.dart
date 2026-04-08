import 'package:record/record.dart';

class AudioService {
  final _record = AudioRecorder();

  Future<void> startRecording() async {
    if (await _record.hasPermission()) {
      // For Web, we don't need a specific path, it handles it in memory
      await _record.start(const RecordConfig(), path: ''); 
    }
  }

  Future<String?> stopRecording() async {
    return await _record.stop();
  }

  // Placeholder for AI Transcription Logic
  Future<String> transcribeAudio(String path) async {
    // This is where we will eventually call the OpenAI/Google API
    await Future.delayed(const Duration(seconds: 2)); 
    return "ሰላም Worku! This is your AI transcribed note."; 
  }
}