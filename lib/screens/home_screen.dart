import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../models/post_model.dart';
import '../services/audio_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _controller = TextEditingController();
  final AudioService _audioService = AudioService();
  final AudioPlayer _player = AudioPlayer();
  late Box<Post> postBox;

  String? _expandedPostId;
  bool _showEmoji = false;
  bool _isRecording = false;
  Uint8List? _fileBytes;
  String? _fileName;
  String? _audio;
  String? _editingPostId;

  // Audio Playback State
  double _audioProgress = 0.0;
  bool _isPlaying = false;
  String? _currentlyPlayingId;

  @override
  void initState() {
    super.initState();
    postBox = Hive.box<Post>('journal_box');
  }

  // Helper to check if a file is an image based on common extensions
  bool _isImage(String? fileName) {
    if (fileName == null) return false;
    final path = fileName.toLowerCase();
    return path.endsWith('.jpg') || path.endsWith('.jpeg') || path.endsWith('.png') || path.endsWith('.gif') || path.endsWith('.webp');
  }

  void _submitPost() async {
    if (_controller.text.isEmpty && _fileBytes == null && _audio == null) return;

    if (_editingPostId != null) {
      final postToUpdate = postBox.values.firstWhere((p) => p.id == _editingPostId);
      postToUpdate.textContent = _controller.text;
      await postToUpdate.save();
    } else {
      final newPost = Post(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        userName: "Worku",
        textContent: _controller.text,
        imageBytes: _fileBytes, 
        audioPath: _audio,
        timestamp: DateTime.now(),
      );
      // We are temporarily reusing imageBytes to store generic file data
      await postBox.add(newPost);

      if (_audio != null) {
        String aiText = await _audioService.transcribeAudio(_audio!);
        newPost.textContent = (newPost.textContent ?? "") + "\n\n[AI Transcription]:\n" + aiText;
        await newPost.save();
      }
    }

    setState(() {
      _controller.clear();
      _fileBytes = null;
      _fileName = null;
      _audio = null;
      _editingPostId = null;
      _showEmoji = false;
    });
  }

  void _showCommentDialog(Post post) {
    final TextEditingController _commentCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Add Comment"),
        content: TextField(
          controller: _commentCtrl,
          decoration: const InputDecoration(hintText: "Write a comment..."),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              if (_commentCtrl.text.isNotEmpty) {
                setState(() {
                  post.comments.add(_commentCtrl.text);
                  post.save();
                });
                Navigator.pop(context);
              }
            },
            child: const Text("Post"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Worku Journal"),
        centerTitle: true,
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: postBox.listenable(),
              builder: (context, Box<Post> box, _) {
                final posts = box.values.toList().reversed.toList();
                return ListView.builder(
                  itemCount: posts.length,
                  itemBuilder: (context, i) => _buildPostItem(posts[i]),
                );
              },
            ),
          ),
          
          if (_fileBytes != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Stack(
                  children: [
                    Container(
                      height: 100, width: 100,
                      decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(10)),
                      child: _isImage(_fileName)
                        ? ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_fileBytes!, fit: BoxFit.cover))
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.insert_drive_file, color: Colors.blue),
                              Text(_fileName ?? "File", style: const TextStyle(fontSize: 10), textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                    ),
                    Positioned(right: -5, top: -5, child: IconButton(icon: const Icon(Icons.cancel, color: Colors.red), onPressed: () => setState(() { _fileBytes = null; _fileName = null; }))),
                  ],
                ),
              ),
            ),

          if (_showEmoji) SizedBox(height: 250, child: EmojiPicker(onEmojiSelected: (cat, emoji) => _controller.text += emoji.emoji)),
          _buildInputSection(),
        ],
      ),
    );
  }

  Widget _buildPostItem(Post post) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_horiz, color: Colors.grey),
                onSelected: (value) {
                  if (value == 'edit') {
                    setState(() { _controller.text = post.textContent ?? ""; _editingPostId = post.id; });
                  } else if (value == 'delete') {
                    post.delete(); setState(() {});
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text("Edit Text")),
                  const PopupMenuItem(value: 'delete', child: Text("Delete", style: TextStyle(color: Colors.red))),
                ],
              ),
            ),
            
            // --- FIXED COMPACT FILE DISPLAY ---
            if (post.imageBytes != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Align(
                  alignment: Alignment.centerLeft, // Keeps the box on the left
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100, 
                      borderRadius: BorderRadius.circular(8)
                    ),
                    child: Builder(builder: (context) {
                      try {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8), 
                          child: Image.memory(
                            post.imageBytes!,
                            // If it's an image, it shows at its natural size (max 200 high)
                            height: _isImage(post.id) ? 200 : null, 
                            errorBuilder: (ctx, err, stack) => Row(
                              mainAxisSize: MainAxisSize.min, // THIS STOPS THE BOX FROM STRETCHING
                              children: const [
                                Icon(Icons.description, size: 24, color: Colors.grey),
                                SizedBox(width: 8),
                                Text("Attachment", style: TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          ),
                        );
                      } catch (e) {
                        return const Icon(Icons.insert_drive_file, size: 30);
                      }
                    }),
                  ),
                ),
              ),
            
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${post.userName} • ${post.timestamp.hour}:${post.timestamp.minute.toString().padLeft(2, '0')}   ",
                  style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                if (post.textContent != null) Expanded(child: Text(post.textContent!, style: const TextStyle(fontSize: 16))),
              ],
            ),

            if (post.audioPath != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon((_isPlaying && _currentlyPlayingId == post.id) ? Icons.pause_circle : Icons.play_circle, color: Colors.blue, size: 40),
                      onPressed: () async {
                        if (_isPlaying && _currentlyPlayingId == post.id) {
                          await _player.pause(); setState(() => _isPlaying = false);
                        } else {
                          setState(() { _isPlaying = true; _currentlyPlayingId = post.id; });
                          await _player.play(UrlSource(post.audioPath!));
                          _player.onPositionChanged.listen((p) {
                            _player.getDuration().then((d) { if (d != null && _currentlyPlayingId == post.id) setState(() => _audioProgress = p.inMilliseconds / d.inMilliseconds); });
                          });
                          _player.onPlayerComplete.listen((_) => setState(() { _isPlaying = false; _audioProgress = 0.0; }));
                        }
                      },
                    ),
                    Expanded(child: LinearProgressIndicator(value: _currentlyPlayingId == post.id ? _audioProgress : 0.0, backgroundColor: Colors.grey.shade200, valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue))),
                  ],
                ),
              ),
            
            if (post.comments.isNotEmpty && _expandedPostId == post.id)
              Padding(
                padding: const EdgeInsets.only(top: 8.0, left: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: post.comments.map((c) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text("💬 $c", style: const TextStyle(fontSize: 13, color: Colors.black87)))).toList(),
                ),
              ),

            const Divider(),

            Row(
              children: [
                IconButton(icon: Icon(post.isLiked ? Icons.favorite : Icons.favorite_border, color: Colors.red), onPressed: () { setState(() { post.isLiked = !post.isLiked; post.save(); }); }),
                GestureDetector(onTap: () => setState(() => _expandedPostId = (_expandedPostId == post.id) ? null : post.id), child: Text("${post.comments.length} comments", style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))),
                const Spacer(),
                IconButton(tooltip: "Add Comment", icon: const Icon(Icons.add_comment_outlined, size: 20, color: Colors.grey), onPressed: () => _showCommentDialog(post)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputSection() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)]),
      child: Column(
        children: [
          if (_audio != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(children: [Chip(label: const Text("Voice Note Ready"), onDeleted: () => setState(() => _audio = null), deleteIcon: const Icon(Icons.close, size: 18), backgroundColor: Colors.blue.shade50)]),
            ),
          Row(
            children: [
              IconButton(tooltip: "Record Voice Note", icon: Icon(_isRecording ? Icons.stop_circle : Icons.mic, color: Colors.red), onPressed: () async {
                if (_isRecording) { _audio = await _audioService.stopRecording(); setState(() => _isRecording = false); }
                else { await _audioService.startRecording(); setState(() => _isRecording = true); }
              }),
              IconButton(tooltip: "Upload All Files", icon: const Icon(Icons.attach_file, color: Colors.blue), onPressed: () async {
                final r = await FilePicker.platform.pickFiles(type: FileType.any);
                if (r != null) setState(() { _fileBytes = r.files.first.bytes; _fileName = r.files.first.name; });
              }),
              IconButton(tooltip: "Add Emoji", icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.orange), onPressed: () => setState(() => _showEmoji = !_showEmoji)),
              Expanded(child: TextField(controller: _controller, decoration: InputDecoration(hintText: _editingPostId != null ? "Editing..." : "What's on your mind?", border: InputBorder.none))),
              IconButton(tooltip: "Send Post", icon: const Icon(Icons.send, color: Colors.green), onPressed: _submitPost),
            ],
          ),
        ],
      ),
    );
  }
}