import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'cart_provider.dart';
import 'localization_provider.dart';
import '../services/voice_command_processor.dart';

/// Sesli asistanın anlık çalışma durumu
enum VoiceAssistantState {
  idle,
  listening,
  processing,
  speaking,
  completed,
  error,
}

class VoiceAssistantProvider with ChangeNotifier {
  stt.SpeechToText? _speech;
  FlutterTts? _tts;

  stt.SpeechToText get _speechInstance => _speech ??= stt.SpeechToText();
  FlutterTts get _ttsInstance => _tts ??= FlutterTts();

  bool _isInitialized = false;
  VoiceAssistantState _state = VoiceAssistantState.idle;
  String _lastWords = '';
  String _assistantReply = '';
  String _statusMessage = '';
  VoiceCommandResult? _lastResult;

  bool get isInitialized => _isInitialized;
  VoiceAssistantState get state => _state;
  bool get isListening => _state == VoiceAssistantState.listening;
  bool get isProcessing => _state == VoiceAssistantState.processing;
  bool get isSpeaking => _state == VoiceAssistantState.speaking;
  bool get isCompleted => _state == VoiceAssistantState.completed;

  String get lastWords => _lastWords;
  String get assistantReply => _assistantReply;
  String get statusMessage => _statusMessage;
  VoiceCommandResult? get lastResult => _lastResult;

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      bool speechAvailable = await _speechInstance.initialize(
        onStatus: (status) {
          _statusMessage = 'Status: $status';
          debugPrint('STT Status: $status');
          if (status == 'notListening' || status == 'done') {
            if (_state == VoiceAssistantState.listening) {
              // Dinleme bittiğinde henüz sonuç işlenmediyse işleme durumuna geç
              _state = VoiceAssistantState.idle;
              notifyListeners();
            }
          }
        },
        onError: (errorNotification) {
          _statusMessage = 'Error: ${errorNotification.errorMsg}';
          debugPrint('STT Error: ${errorNotification.errorMsg}');
          if (_state == VoiceAssistantState.listening) {
            _state = VoiceAssistantState.error;
            notifyListeners();
          }
        },
      );

      final tts = _ttsInstance;
      await tts.setLanguage('tr-TR');
      await tts.setSpeechRate(0.55);
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);

      tts.setCompletionHandler(() {
        if (_state == VoiceAssistantState.speaking) {
          _state = VoiceAssistantState.completed;
          notifyListeners();
        }
      });

      tts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        if (_state == VoiceAssistantState.speaking) {
          _state = VoiceAssistantState.completed;
          notifyListeners();
        }
      });

      _isInitialized = speechAvailable;
      notifyListeners();
    } catch (e) {
      _statusMessage = 'Initialization failed: $e';
      _state = VoiceAssistantState.error;
      debugPrint('Voice assistant initialization error: $e');
    }
  }

  Future<void> speak(String text, {required bool isTurkish}) async {
    try {
      final tts = _ttsInstance;
      await tts.stop();
      await tts.setLanguage(isTurkish ? 'tr-TR' : 'en-US');
      await tts.speak(text);
    } catch (e) {
      debugPrint('TTS Error: $e');
    }
  }

  /// Sesli dinlemeyi başlatır
  Future<void> startListening(BuildContext context) async {
    final localization = Provider.of<LocalizationProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final isTurkish = localization.isTurkish;

    await init();
    if (!_isInitialized) {
      _statusMessage = 'Speech recognition not available';
      _state = VoiceAssistantState.error;
      notifyListeners();
      await speak(
        isTurkish
            ? 'Ses tanıma sistemi şu anda kullanılamıyor. Lütfen mikrofon izinlerini kontrol edin.'
            : 'Speech recognition is not available. Please check microphone permissions.',
        isTurkish: isTurkish,
      );
      return;
    }

    _lastWords = '';
    _assistantReply = '';
    _lastResult = null;
    _state = VoiceAssistantState.listening;
    _statusMessage = 'Listening...';
    notifyListeners();

    try {
      await _speechInstance.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: isTurkish ? 'tr_TR' : 'en_US',
          listenFor: const Duration(seconds: 25),
          pauseFor: const Duration(milliseconds: 1500),
        ),
        onResult: (result) async {
          _lastWords = result.recognizedWords;
          _statusMessage = 'Recognizing...';
          notifyListeners();

          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            await _executeCommand(result.recognizedWords, cart: cart, isTurkish: isTurkish);
          }
        },
      );
    } catch (e) {
      _state = VoiceAssistantState.error;
      _statusMessage = 'Listening failed: $e';
      notifyListeners();
    }
  }

  /// Doğrudan metin komutu çalıştırma (Test veya klavye girişi için)
  Future<void> processTextCommand(String command, BuildContext context) async {
    final localization = Provider.of<LocalizationProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final isTurkish = localization.isTurkish;

    _lastWords = command;
    await _executeCommand(command, cart: cart, isTurkish: isTurkish);
  }

  Future<void> _executeCommand(String command, {
    required CartProvider cart,
    required bool isTurkish,
  }) async {
    if (_state == VoiceAssistantState.processing || _state == VoiceAssistantState.speaking) return;

    await _speechInstance.stop();
    _state = VoiceAssistantState.processing;
    _statusMessage = 'Processing...';
    notifyListeners();

    try {
      final result = await VoiceCommandProcessor.processCommand(
        command,
        cart: cart,
        isTurkish: isTurkish,
      );

      _lastResult = result;
      _assistantReply = result.speechFeedback;
      _state = VoiceAssistantState.speaking;
      _statusMessage = 'Speaking...';
      notifyListeners();

      await speak(_assistantReply, isTurkish: isTurkish);

      _state = VoiceAssistantState.completed;
      _statusMessage = 'Completed';
      notifyListeners();
    } catch (e) {
      _statusMessage = 'Processing error: $e';
      _assistantReply = isTurkish ? 'Komut işlenirken bir hata oluştu.' : 'An error occurred while processing command.';
      _state = VoiceAssistantState.error;
      notifyListeners();
    }
  }

  Future<void> stopListening() async {
    await _speechInstance.stop();
    if (_state == VoiceAssistantState.listening) {
      _state = VoiceAssistantState.idle;
    }
    _statusMessage = 'Stopped';
    notifyListeners();
  }

  void reset() {
    _state = VoiceAssistantState.idle;
    _lastWords = '';
    _assistantReply = '';
    _lastResult = null;
    notifyListeners();
  }
}
