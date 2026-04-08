import 'dart:typed_data';
import 'package:hive/hive.dart';

part 'post_model.g.dart'; 

@HiveType(typeId: 0)
class Post extends HiveObject {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String userName;
  @HiveField(2)
  final DateTime timestamp;
  @HiveField(3)
  String? textContent; 
  @HiveField(4)
  final Uint8List? imageBytes;
  @HiveField(5)
  final String? audioPath;
  @HiveField(6)
  bool isLiked;
  @HiveField(7)
  List<String> comments;

  Post({
    required this.id,
    this.userName = "Worku",
    required this.timestamp,
    this.textContent,
    this.imageBytes,
    this.audioPath,
    this.isLiked = false,
    List<String>? comments,
  }) : this.comments = comments ?? [];
}