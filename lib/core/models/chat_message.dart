/// Modèle représentant un message dans le chat
class ChatMessage {
  final String text;
  final bool isLocal; // true = message envoyé par moi, false = reçu
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isLocal,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  String toString() => 'ChatMessage(text: $text, isLocal: $isLocal, timestamp: $timestamp)';
}
