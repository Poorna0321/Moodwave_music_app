import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class AccountPage extends StatefulWidget {
  final String? defaultEmotion;

  const AccountPage({super.key, this.defaultEmotion});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _titleController = TextEditingController();
  final _artistController = TextEditingController();
  final _urlController = TextEditingController();
  String _selectedCategory = "Happy";
  String? _selectedFilePath;
  bool _isUrlMode = true;
  final _categories = ["Happy", "Sad", "Neutral"];
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    if (widget.defaultEmotion != null &&
        _categories.contains(widget.defaultEmotion)) {
      _selectedCategory = widget.defaultEmotion!;
    }
  }

  Future<bool> _requestStoragePermission() async {
    // Try requesting READ_MEDIA_AUDIO (Android 13+)
    if (await Permission.audio.request().isGranted) {
      return true;
    }
    // Fallback to READ_EXTERNAL_STORAGE (Android 12 and below)
    if (await Permission.storage.request().isGranted) {
      return true;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Storage permission denied')));
    return false;
  }

  Future<void> _pickAudioFile() async {
    if (!await _requestStoragePermission()) {
      return;
    }

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFilePath = result.files.single.path!;
        });
        String fileName = result.files.single.name;
        String titleWithoutExtension = fileName.split('.').first;
        _titleController.text = titleWithoutExtension;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Selected: ${result.files.single.name}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error picking file: $e")));
    }
  }

  Future<void> _addSong() async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login first!")));
      return;
    }

    final title = _titleController.text.trim();
    final artist = _artistController.text.trim();

    if (title.isEmpty || artist.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Title and Artist are required!")),
      );
      return;
    }

    String source;
    if (_isUrlMode) {
      final url = _urlController.text.trim();
      if (url.isEmpty || !Uri.parse(url).isAbsolute) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Valid URL is required!")));
        return;
      }
      source = url;
    } else {
      if (_selectedFilePath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select an audio file!")),
        );
        return;
      }
      source = _selectedFilePath!;
    }

    final dbRef =
        FirebaseDatabase.instance
            .ref("users/${_currentUser!.uid}/songs/$_selectedCategory")
            .push();

    await dbRef.set({
      "title": title,
      "artist": artist,
      "source": source,
      "duration": "3:00",
      "isLocal": !_isUrlMode,
    });

    print(
      "Song saved to path: users/${_currentUser!.uid}/songs/$_selectedCategory",
    );

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Song added successfully!")));

    _titleController.clear();
    _artistController.clear();
    _urlController.clear();
    setState(() {
      _selectedFilePath = null;
    });
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    setState(() {
      _currentUser = null;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Logged out successfully")));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Account"),
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF6B46C1), Color(0xFF3B82F6)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_currentUser != null) ...[
              CircleAvatar(
                radius: 40,
                backgroundColor: const Color(0xFF5FC2CF).withOpacity(0.3),
                child: const Icon(
                  Icons.account_circle,
                  size: 60,
                  color: Color(0xFF1723AA),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _currentUser!.displayName ?? "User",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF7A15CD),
                ),
              ),
              Text(
                _currentUser!.email ?? "",
                style: TextStyle(
                  fontSize: 16,
                  color: const Color(0xFF0B4AEA).withOpacity(0.8),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _logout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "Logout",
                  style: TextStyle(color: Colors.white),
                ),
              ),
              const Divider(color: Colors.white70, height: 40),
            ] else ...[
              Text(
                "Please login to access your account and add songs.",
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white.withOpacity(0.9),
                ),
                textAlign: TextAlign.center,
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isUrlMode = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          _isUrlMode ? const Color(0xFF6B46C1) : Colors.grey,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "URL",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isUrlMode = false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          !_isUrlMode ? const Color(0xFF6B46C1) : Colors.grey,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "Browse File",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: "Song Title",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _artistController,
              decoration: const InputDecoration(
                labelText: "Artist",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            if (_isUrlMode) ...[
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(
                  labelText: "Song URL",
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    if (_selectedFilePath != null)
                      Text(
                        "Selected: ${_selectedFilePath!.split('/').last}",
                        style: const TextStyle(color: Colors.green),
                        textAlign: TextAlign.center,
                      )
                    else
                      const Text("No file selected"),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _pickAudioFile,
                      icon: const Icon(Icons.folder_open, color: Colors.white),
                      label: const Text(
                        "Browse Audio Files",
                        style: TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B82F6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: const InputDecoration(
                labelText: "Category",
                border: OutlineInputBorder(),
              ),
              items:
                  _categories
                      .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                      )
                      .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _currentUser != null ? _addSong : null,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 50,
                  vertical: 16,
                ),
                backgroundColor: const Color(0xFF6B46C1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                "Add Song",
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
