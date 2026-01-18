// setup.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vawc_alert_clean/home.dart';
import 'package:image_picker/image_picker.dart';

// Firebase imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

// Image processing for thumbnails
import 'package:image/image.dart' as img;

class SetUp extends StatefulWidget {
  const SetUp({super.key});

  @override
  State<SetUp> createState() => _SetUpState();
}

class _SetUpState extends State<SetUp> {
  // form controllers & focus nodes
  bool isChecked = false;
  bool _isSaving = false;

  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  final FocusNode _firstNameFocus = FocusNode();
  final FocusNode _lastNameFocus = FocusNode();
  final FocusNode _mobileFocus = FocusNode();
  final FocusNode _addressFocus = FocusNode();

  // ID Type (required)
  static const List<String> _idTypes = [
    'Philippine Identification (PhilID) Card (National ID)',
    'Driver\'s License issued by the Land Transportation Office (LTO)',
    'Unified Multi-Purpose ID (UMID) Card (for SSS and GSIS members)',
    'Voter\'s ID from the Commission on Elections (COMELEC)',
    'New Postal ID (issued 2015 onwards)',
    'Senior Citizen ID',
    'Taxpayer\'s Identification Number (TIN) ID',
    'Barangay ID',
  ];
  String? _selectedIdType;

  // image state (Front & Back, both required)
  final ImagePicker _picker = ImagePicker();
  File? _frontFile;
  File? _backFile;

  Uint8List? _frontBytes;
  Uint8List? _backBytes;

  // =======================
  // Center popups (replacing SnackBars)
  // =======================

  Future<void> _showAutoCenterPopup(
      String message, {
        Duration showFor = const Duration(milliseconds: 1700),
      }) async {
    if (!mounted) return;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'auto-popup',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dCtx, a1, a2) {
        Future.delayed(showFor, () {
          if (Navigator.of(dCtx).canPop()) Navigator.of(dCtx).pop();
        });

        return SafeArea(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 330),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 17,
                    fontWeight: FontWeight.w400, // ✅ NOT BOLD
                    height: 1.35,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (dCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  // =======================
  // Center loader popup (replaces progress dialog)
  // =======================

  void _showBlockingLoader() {
    if (!mounted) return;
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'saving',
      barrierColor: Colors.black.withOpacity(0.25),
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (dCtx, a1, a2) {
        return SafeArea(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 180,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: 6),
                    CircularProgressIndicator(strokeWidth: 3),
                    SizedBox(height: 14),
                    Text(
                      'Saving...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w400, // ✅ NOT BOLD
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (dCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  void _hideBlockingLoader() {
    if (!mounted) return;
    // closes the loader dialog (root navigator)
    if (Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // Ensure there's always a Firebase user (anonymous guest gets a uid)
  Future<User> _ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    if (current != null) return current;
    final cred = await auth.signInAnonymously();
    return cred.user!;
  }

  // ------- image pickers for a given side (front/back) -------
  Future<void> _pickImageFromGallery({required bool isFront}) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 4096,
        imageQuality: 90,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          if (isFront) {
            _frontFile = File(picked.path);
            _frontBytes = bytes;
          } else {
            _backFile = File(picked.path);
            _backBytes = bytes;
          }
        });
      }
    } catch (e) {
      debugPrint('pickImageFromGallery error: $e');
      await _showAutoCenterPopup('Failed to pick image');
    }
  }

  Future<void> _pickImageFromCamera({required bool isFront}) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 4096,
        imageQuality: 90,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          if (isFront) {
            _frontFile = File(picked.path);
            _frontBytes = bytes;
          } else {
            _backFile = File(picked.path);
            _backBytes = bytes;
          }
        });
      }
    } catch (e) {
      debugPrint('pickImageFromCamera error: $e');
      await _showAutoCenterPopup('Failed to capture image');
    }
  }

  // Shows a bottom sheet for Front or Back
  void _showPickerOptions({required bool isFront}) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text('Take ${isFront ? 'Front' : 'Back'} Photo'),
                onTap: () {
                  Navigator.of(context).pop();
                  _pickImageFromCamera(isFront: isFront);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text('Choose ${isFront ? 'Front' : 'Back'} from Gallery'),
                onTap: () {
                  Navigator.of(context).pop();
                  _pickImageFromGallery(isFront: isFront);
                },
              ),
              if ((isFront ? _frontFile : _backFile) != null)
                ListTile(
                  leading: const Icon(Icons.delete),
                  title: Text('Remove ${isFront ? 'Front' : 'Back'} Image'),
                  onTap: () {
                    Navigator.of(context).pop();
                    setState(() {
                      if (isFront) {
                        _frontFile = null;
                        _frontBytes = null;
                      } else {
                        _backFile = null;
                        _backBytes = null;
                      }
                    });
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _firstNameFocus.dispose();
    _lastNameFocus.dispose();
    _mobileFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  // --- Helpers: thumbnail creation & upload ---

  Uint8List _makeThumb(Uint8List originalBytes) {
    final decoded = img.decodeImage(originalBytes);
    if (decoded == null) throw Exception('Unable to decode image for thumbnail');
    final oriented = img.bakeOrientation(decoded);
    final resized = img.copyResize(oriented, width: 600);
    return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
  }

  Future<Map<String, String>> _uploadWithThumb({
    required Uint8List originalBytes,
    required Reference originalRef,
    required Reference thumbRef,
  }) async {
    final originalTask = await originalRef.putData(
      originalBytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    final originalUrl = await originalTask.ref.getDownloadURL();

    final thumbBytes = _makeThumb(originalBytes);
    final thumbTask = await thumbRef.putData(
      thumbBytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    final thumbUrl = await thumbTask.ref.getDownloadURL();

    return {'url': originalUrl, 'thumb': thumbUrl};
  }

  Future<Map<String, String>> _uploadIdPair({
    required String uid,
    required Uint8List frontBytes,
    required Uint8List backBytes,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final baseRef = FirebaseStorage.instance.ref().child('id_photos/$uid');

    final frontOriginalRef = baseRef.child('id_front_$ts.jpg');
    final frontThumbRef = baseRef.child('id_front_${ts}_thumb.jpg');

    final backOriginalRef = baseRef.child('id_back_$ts.jpg');
    final backThumbRef = baseRef.child('id_back_${ts}_thumb.jpg');

    final front = await _uploadWithThumb(
      originalBytes: frontBytes,
      originalRef: frontOriginalRef,
      thumbRef: frontThumbRef,
    );

    final back = await _uploadWithThumb(
      originalBytes: backBytes,
      originalRef: backOriginalRef,
      thumbRef: backThumbRef,
    );

    return {
      'frontUrl': front['url']!,
      'frontThumbUrl': front['thumb']!,
      'backUrl': back['url']!,
      'backThumbUrl': back['thumb']!,
    };
  }

  /// Accepts `09171234567` or `+639171234567` and returns `+639171234567`.
  /// Returns `null` if invalid.
  String? _normalizePhMobile(String input) {
    final raw = input.replaceAll(RegExp(r'\s|-'), '');
    final phRegex = RegExp(r'^(?:\+63|0)9\d{9}$');
    if (!phRegex.hasMatch(raw)) return null;
    if (raw.startsWith('+63')) return raw;
    if (raw.startsWith('09')) return '+63${raw.substring(1)}';
    return null;
  }

  // ----------------- SAVE PROFILE -----------------
  Future<void> _saveProfile() async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final address = _addressController.text.trim();
    final mobileRaw = _mobileController.text.trim();

    if (firstName.isEmpty || lastName.isEmpty || mobileRaw.isEmpty || address.isEmpty) {
      await _showAutoCenterPopup(
        'Please fill in First name, Last name, Mobile number, and Address',
      );
      return;
    }

    final normalizedMobile = _normalizePhMobile(mobileRaw);
    if (normalizedMobile == null) {
      await _showAutoCenterPopup(
        'Please enter a valid PH mobile number (0917… or +63917…)',
      );
      return;
    }

    if (_selectedIdType == null) {
      await _showAutoCenterPopup('Please select the Valid ID type');
      return;
    }

    if (_frontFile == null || _backFile == null || _frontBytes == null || _backBytes == null) {
      await _showAutoCenterPopup(
        'Please upload the FRONT and BACK photos of your Valid ID',
      );
      return;
    }

    if (!isChecked) {
      await _showAutoCenterPopup('You must agree to the terms and conditions');
      return;
    }

    if (mounted) setState(() => _isSaving = true);

    _showBlockingLoader();

    try {
      final user = await _ensureSignedIn();

      // 1) Upload both images + thumbnails
      final upload = await _uploadIdPair(
        uid: user.uid,
        frontBytes: _frontBytes!,
        backBytes: _backBytes!,
      );

      // 2) Single profile write
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'firstName': firstName,
        'lastName': lastName,
        'address': address,

        'mobileNumber': mobileRaw,
        'mobileE164': normalizedMobile,

        'idType': _selectedIdType,
        'idImageFrontUrl': upload['frontUrl'],
        'idImageFrontThumbUrl': upload['frontThumbUrl'],
        'idImageBackUrl': upload['backUrl'],
        'idImageBackThumbUrl': upload['backThumbUrl'],

        'agreedToTerms': isChecked,

        'hasProfile': false,
        'status': 'pending',

        'email': user.email,
        'provider': user.providerData.isNotEmpty ? user.providerData.first.providerId : 'unknown',
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 3) Notification for submission
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .add({
        'type': 'account_application_submitted',
        'title': 'Application submitted',
        'body': 'Your account setup application has been submitted and is pending approval.',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });

      _hideBlockingLoader();

      // ✅ Center popup (NOT bold) instead of SnackBar
      await _showAutoCenterPopup(
        'Your account application has been submitted and is pending approval.\n\n'
            'Please check your email from time to time for the status of your account application.',
        showFor: const Duration(milliseconds: 2600),
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } catch (e, st) {
      debugPrint('Save profile error: $e\n$st');
      _hideBlockingLoader();
      await _showAutoCenterPopup('Failed to save profile: $e', showFor: const Duration(milliseconds: 2200));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final double screenWidth = mediaSize.width;

    final double scaleFactor = (screenWidth / 390).clamp(0.85, 1.4);

    final double navHeight = 56 * scaleFactor;
    final double logoMaxWidth = (screenWidth * 0.22).clamp(48.0, 140.0);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/setup_bg.png"),
            fit: BoxFit.cover,
          ),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 16 * scaleFactor,
                right: 16 * scaleFactor,
                top: 0,
                bottom: MediaQuery.of(context).viewInsets.bottom + (24 * scaleFactor),
              ),
              child: Column(
                children: [
                  SizedBox(height: 16 * scaleFactor),
                  Align(
                    alignment: const Alignment(-.98, 0),
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      child: Image.asset("assets/arrow-left.png", width: 45 * scaleFactor),
                    ),
                  ),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: logoMaxWidth,
                          maxHeight: navHeight,
                          minHeight: navHeight * 0.6,
                        ),
                        child: SizedBox(
                          height: navHeight,
                          child: FittedBox(
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                            child: Image.asset(
                              "assets/vawca_logo.png",
                              height: navHeight,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: logoMaxWidth,
                                  height: navHeight,
                                  color: Colors.transparent,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.image_not_supported,
                                    size: navHeight * 0.5,
                                    color: Colors.grey,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8 * scaleFactor),
                      Expanded(
                        child: Text(
                          "SET UP YOUR VAWC ALERT ACCOUNT",
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 18.8 * scaleFactor,
                            fontFamily: "Inter",
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 10 * scaleFactor),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "First Name",
                      style: TextStyle(fontSize: 20 * scaleFactor, color: const Color(0xFF878181)),
                    ),
                  ),

                  Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: mediaSize.width * 0.85,
                      child: TextField(
                        controller: _firstNameController,
                        focusNode: _firstNameFocus,
                        keyboardType: TextInputType.name,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: "First Name",
                          hintStyle: TextStyle(fontSize: 16 * scaleFactor, color: Colors.grey),
                          border: const OutlineInputBorder(),
                          fillColor: const Color(0xFFF0E1EC),
                          filled: true,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 12 * scaleFactor,
                            horizontal: 12 * scaleFactor,
                          ),
                        ),
                        style: TextStyle(fontSize: 16 * scaleFactor),
                      ),
                    ),
                  ),

                  SizedBox(height: 10 * scaleFactor),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Last Name",
                      style: TextStyle(fontSize: 20 * scaleFactor, color: const Color(0xFF878181)),
                    ),
                  ),

                  Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: mediaSize.width * 0.85,
                      child: TextField(
                        controller: _lastNameController,
                        focusNode: _lastNameFocus,
                        keyboardType: TextInputType.name,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: "Last Name",
                          hintStyle: TextStyle(fontSize: 16 * scaleFactor, color: Colors.grey),
                          border: const OutlineInputBorder(),
                          fillColor: const Color(0xFFF0E1EC),
                          filled: true,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 12 * scaleFactor,
                            horizontal: 12 * scaleFactor,
                          ),
                        ),
                        style: TextStyle(fontSize: 16 * scaleFactor),
                      ),
                    ),
                  ),

                  SizedBox(height: 10 * scaleFactor),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Mobile Number",
                      style: TextStyle(fontSize: 20 * scaleFactor, color: const Color(0xFF878181)),
                    ),
                  ),

                  Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: mediaSize.width * 0.85,
                      child: TextField(
                        controller: _mobileController,
                        focusNode: _mobileFocus,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
                          LengthLimitingTextInputFormatter(14),
                        ],
                        decoration: InputDecoration(
                          hintText: "e.g. 09171234567 or +639171234567",
                          hintStyle: TextStyle(fontSize: 16 * scaleFactor, color: Colors.grey),
                          border: const OutlineInputBorder(),
                          fillColor: const Color(0xFFF0E1EC),
                          filled: true,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 12 * scaleFactor,
                            horizontal: 12 * scaleFactor,
                          ),
                        ),
                        style: TextStyle(fontSize: 16 * scaleFactor),
                      ),
                    ),
                  ),

                  SizedBox(height: 10 * scaleFactor),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Address",
                      style: TextStyle(fontSize: 20 * scaleFactor, color: const Color(0xFF878181)),
                    ),
                  ),

                  Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: mediaSize.width * 0.85,
                      child: TextField(
                        controller: _addressController,
                        focusNode: _addressFocus,
                        keyboardType: TextInputType.streetAddress,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: "Address",
                          hintStyle: TextStyle(fontSize: 16 * scaleFactor, color: Colors.grey),
                          border: const OutlineInputBorder(),
                          fillColor: const Color(0xFFF0E1EC),
                          filled: true,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 12 * scaleFactor,
                            horizontal: 12 * scaleFactor,
                          ),
                        ),
                        style: TextStyle(fontSize: 16 * scaleFactor),
                        maxLines: 2,
                      ),
                    ),
                  ),

                  SizedBox(height: 18 * scaleFactor),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Valid ID Type",
                      style: TextStyle(fontSize: 20 * scaleFactor, color: const Color(0xFF878181)),
                    ),
                  ),
                  SizedBox(height: 6 * scaleFactor),
                  SizedBox(
                    width: mediaSize.width * 0.85,
                    child: DropdownButtonFormField<String>(
                      value: _selectedIdType,
                      isExpanded: true,
                      menuMaxHeight: 420,
                      icon: const Icon(Icons.arrow_drop_down),
                      items: _idTypes
                          .map(
                            (t) => DropdownMenuItem<String>(
                          value: t,
                          child: Text(
                            t,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14 * scaleFactor),
                          ),
                        ),
                      )
                          .toList(),
                      onChanged: (v) => setState(() => _selectedIdType = v),
                      decoration: InputDecoration(
                        hintText: 'Select Valid ID',
                        border: const OutlineInputBorder(),
                        fillColor: const Color(0xFFF0E1EC),
                        filled: true,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          vertical: 12 * scaleFactor,
                          horizontal: 12 * scaleFactor,
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 22 * scaleFactor),

                  Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: mediaSize.width * 0.85,
                      child: Text(
                        "Upload the front and back of your ID. Ensure the images are not blurry.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15 * scaleFactor, color: const Color(0xFF878181)),
                      ),
                    ),
                  ),

                  Transform.translate(
                    offset: Offset(0, 12 * scaleFactor),
                    child: Container(
                      width: mediaSize.width * 0.31,
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: Colors.white, width: 1)),
                      ),
                    ),
                  ),

                  SizedBox(height: 12 * scaleFactor),

                  _IdSideSection(
                    title: 'Front of Valid ID (required)',
                    file: _frontFile,
                    onTapPick: () => _showPickerOptions(isFront: true),
                    scaleFactor: scaleFactor,
                    mediaSize: mediaSize,
                  ),

                  SizedBox(height: 14 * scaleFactor),

                  _IdSideSection(
                    title: 'Back of Valid ID (required)',
                    file: _backFile,
                    onTapPick: () => _showPickerOptions(isFront: false),
                    scaleFactor: scaleFactor,
                    mediaSize: mediaSize,
                  ),

                  SizedBox(height: 16 * scaleFactor),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Transform.scale(
                        scale: scaleFactor,
                        child: Checkbox(
                          value: isChecked,
                          onChanged: (bool? value) {
                            setState(() => isChecked = value ?? false);
                          },
                        ),
                      ),
                      SizedBox(width: 6 * scaleFactor),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("I agree to the ", style: TextStyle(fontSize: 13 * scaleFactor)),
                                MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(builder: (_) => const HomePage()),
                                        );
                                      },
                                      child: Text(
                                        "Terms and Conditions",
                                        style: TextStyle(
                                          fontSize: 13 * scaleFactor,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 2 * scaleFactor),
                            Text("as set out in the user agreement", style: TextStyle(fontSize: 13 * scaleFactor)),
                          ],
                        ),
                      ),
                    ],
                  ),

                  Padding(
                    padding: EdgeInsets.only(top: 25 * scaleFactor, bottom: 23 * scaleFactor),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        minimumSize: Size(mediaSize.width * 0.65, 40 * scaleFactor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _isSaving ? null : _saveProfile,
                      child: _isSaving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(
                        "SAVE",
                        style: TextStyle(
                          fontSize: 20 * scaleFactor,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFD4229F),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IdSideSection extends StatelessWidget {
  final String title;
  final File? file;
  final VoidCallback onTapPick;
  final Size mediaSize;
  final double scaleFactor;

  const _IdSideSection({
    required this.title,
    required this.file,
    required this.onTapPick,
    required this.mediaSize,
    required this.scaleFactor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 16.5 * scaleFactor, color: const Color(0xFF878181))),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: file == null
              ? GestureDetector(
            onTap: onTapPick,
            child: Container(
              key: const ValueKey('empty'),
              width: mediaSize.width * 0.85,
              height: mediaSize.height * 0.20,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black, width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  'Tap to upload',
                  style: TextStyle(fontSize: 14 * scaleFactor, color: Colors.black87),
                ),
              ),
            ),
          )
              : GestureDetector(
            key: ValueKey('preview_$title'),
            onTap: onTapPick,
            child: Container(
              width: mediaSize.width * 0.85,
              height: mediaSize.height * 0.20,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black, width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  file!,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton.icon(
            onPressed: onTapPick,
            icon: const Icon(Icons.camera_alt),
            label: FittedBox(
              child: Text('Upload ${title.split(' ').first}', style: TextStyle(fontSize: 15 * scaleFactor)),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4229F),
              foregroundColor: Colors.white,
              minimumSize: Size(mediaSize.width * 0.45, 40 * scaleFactor),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }
}
