import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/chat_repository.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.propertyId});
  final String propertyId;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  late Future<String> _conversation;
  @override
  void initState() {
    super.initState();
    _conversation = context.read<ChatRepository>().conversationFor(
      widget.propertyId,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chat pemilik kos')),
    body: FutureBuilder<String>(
      future: _conversation,
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final id = snapshot.data!;
        return Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: context.read<ChatRepository>().messages(id),
                builder: (context, messages) {
                  final rows = messages.data ?? [];
                  if (rows.isEmpty)
                    return const Center(
                      child: Text('Mulai percakapan dengan pemilik kos.'),
                    );
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: rows
                        .map(
                          (m) => Align(
                            alignment: Alignment.centerRight,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(m['body']?.toString() ?? ''),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        decoration: const InputDecoration(
                          hintText: 'Tulis pesan',
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        final text = _text.text.trim();
                        if (text.isEmpty) return;
                        await context.read<ChatRepository>().send(id, text);
                        _text.clear();
                      },
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
