import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class FirebaseServices {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;

  Future<String> uploadFile(File file, String folder) async {
    final fileName = DateTime.now().millisecondsSinceEpoch.toString();
    final ref = storage.ref().child('$folder/$fileName');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<void> saveUserData({
    required String firstName,
    required String lastName,
    required String address,
    required String contact,
    required String idUrl,
    required List<String> imageUrls,
    required List<String> videoUrls,
  }) async {
    await firestore.collection('users').add({
      'first_name': firstName,
      'last_name': lastName,
      'address': address,
      'contact': contact,
      'id_url': idUrl,
      'images': imageUrls,
      'videos': videoUrls,
      'created_at': FieldValue.serverTimestamp(),
    });
  }
}
