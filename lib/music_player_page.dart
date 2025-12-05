import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_page.dart';
import 'account_page.dart';
import 'dart:io';

class MusicPlayerPage extends StatefulWidget {
  final String emotion;

  const MusicPlayerPage({super.key, required this.emotion});

  @override
  State<MusicPlayerPage> createState() => _MusicPlayerPageState();
}

class _MusicPlayerPageState extends State<MusicPlayerPage> {
  late AudioPlayer _audioPlayer;
  int _currentTrackIndex = 0;
  bool _isPlaying = false;
  List<Map<String, dynamic>> selectedPlaylist = [];
  bool _isLoading = true;
  bool _isReorderMode = false;
  bool _isSavingOrder = false;

  bool _isSearching = false;
  String _searchQuery = '';
  List<Map<String, dynamic>> _filteredPlaylist = [];
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _searchController = TextEditingController(); // Initialize here
    _fetchPlaylist();
    _setupAudioPlayerListeners();
    _audioPlayer.playerStateStream.listen((state) {
      setState(() {
        _isPlaying = state.playing;
      });
    });
  }

  Future<bool> _assetExists(String path) async {
    try {
      await DefaultAssetBundle.of(context).load(path);
      return true;
    } catch (e) {
      print('Asset not found: $path');
      return false;
    }
  }

  Future<bool> _fileExists(String path) async {
    try {
      return await File(path).exists();
    } catch (e) {
      print('File not found: $path');
      return false;
    }
  }

  Future<void> _fetchPlaylist() async {
    setState(() => _isLoading = true);

    try {
      String emotionKey =
          widget.emotion.contains("Happy")
              ? "Happy"
              : widget.emotion.contains("Sad")
              ? "Sad"
              : "Neutral";

      List<Map<String, dynamic>> songs = [];

      // Define static asset songs for each emotion
      final Map<String, List<Map<String, dynamic>>> assetSongs = {
        'Happy': [
          {
            'title': 'Rosa Kalpana',
            'artist': 'Sanka Dineth',
            'duration': '3:02',
            'source': 'assets/audio/happy_song1.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'happy_song1',
            'order': 0,
          },

          {
            'title': 'Hinipeththatama Naga',
            'artist': 'Bathiya & Santhush',
            'duration': '3:42',
            'source': 'assets/audio/happy_song2.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'happy_song2',
            'order': 0,
          },

          {
            'title': 'Chammak Challo',
            'artist': 'Vishal-Shekhar, Akon',
            'duration': '3:47',
            'source': 'assets/audio/happy_song3.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'happy_song3',
            'order': 0,
          },
        ],
        'Sad': [
          {
            'title': 'Mn thawa dura thaniyama..',
            'artist': 'Poorna Sachintha',
            'duration': '3:46',
            'source': 'assets/audio/sad_song1.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'sad_song1',
            'order': 0,
          },
          {
            'title': 'Bhula Dena',
            'artist': 'Mustafa Zahid',
            'duration': '4:00',
            'source': 'assets/audio/sad_song2.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'sad_song2',
            'order': 0,
          },
          {
            'title': 'Ahan Inna',
            'artist': '	Mekala Gamage',
            'duration': '4:55',
            'source': 'assets/audio/sad_song3.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'sad_song3',
            'order': 0,
          },
        ],
        'Neutral': [
          {
            'title': 'Bye Bye Bye',
            'artist': 'Artist 4',
            'duration': '3:20',
            'source': 'assets/audio/neutral_song1.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'neutral_song1',
            'order': 0,
          },
          {
            'title': 'Ananthayata Yana Para Dige',
            'artist': 'Kasun Kalhara',
            'duration': '5:19',
            'source': 'assets/audio/neutral_song2.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'neutral_song2',
            'order': 0,
          },
          {
            'title': 'Chandrayan Pidu',
            'artist': '	Daddy',
            'duration': '4:41',
            'source': 'assets/audio/neutral_song3.mp3',
            'isLocal': true,
            'isDefault': true,
            'songKey': 'neutral_song3',
            'order': 0,
          },
        ],
      };

      Map<String, bool> hiddenSongs = {};
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final hiddenRef = FirebaseDatabase.instance.ref(
          'users/${user.uid}/hiddenSongs/$emotionKey',
        );
        final hiddenSnapshot = await hiddenRef.get();

        if (hiddenSnapshot.exists) {
          hiddenSongs = Map<String, bool>.from(hiddenSnapshot.value as Map);
        }
      }

      // Add asset songs for the current emotion, only if they exist
      if (assetSongs.containsKey(emotionKey)) {
        for (var song in assetSongs[emotionKey]!) {
          if (await _assetExists(song['source']) &&
              !hiddenSongs.containsKey(song['songKey'])) {
            songs.add(song);
            print('Added asset song: ${song['title']} (${song['source']})');
          } else if (hiddenSongs.containsKey(song['songKey'])) {
            print('Skipping hidden asset: ${song['source']}');
          } else {
            print('Skipping unavailable asset: ${song['source']}');
          }
        }
      }

      // Fetch user-added songs from Firebase

      if (user != null) {
        final userRef = FirebaseDatabase.instance.ref(
          'users/${user.uid}/songs/$emotionKey',
        );
        final userSnapshot = await userRef.get();

        if (userSnapshot.exists) {
          final userData = userSnapshot.value as Map<dynamic, dynamic>;
          userData.forEach((key, value) {
            final songData = Map<String, dynamic>.from(value as Map);
            songs.add({
              'title': songData['title'] ?? 'Unknown',
              'artist': songData['artist'] ?? 'Unknown',
              'duration': songData['duration'] ?? '3:00',
              'source': songData['source'] ?? '',
              'isLocal': songData['isLocal'] ?? false,
              'isDefault': false,
              'songKey': key,
              'order': songData['order'] ?? songs.length,
            });
          });
        }

        // Load custom order for default songs
        final defaultOrderRef = FirebaseDatabase.instance.ref(
          'users/${user.uid}/defaultSongOrder/$emotionKey',
        );
        final defaultOrderSnapshot = await defaultOrderRef.get();

        if (defaultOrderSnapshot.exists) {
          final orderData = defaultOrderSnapshot.value as Map<dynamic, dynamic>;
          // Update order for default songs based on saved preferences
          for (var song in songs) {
            if (song['isDefault'] == true &&
                orderData.containsKey(song['songKey'])) {
              song['order'] = orderData[song['songKey']]['order'];
            }
          }
        }
      }

      // Sort by order field
      songs.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));

      setState(() {
        selectedPlaylist = songs;
        _isLoading = false;
      });

      if (songs.isNotEmpty) {
        await _playTrack(0);
      }
    } catch (e, stackTrace) {
      print('Error fetching playlist: $e\n$stackTrace');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _savePlaylistOrder() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isSavingOrder = true);

    try {
      String emotionKey =
          widget.emotion.contains("Happy")
              ? "Happy"
              : widget.emotion.contains("Sad")
              ? "Sad"
              : "Neutral";

      // Update order for ALL songs (including default ones)
      for (int i = 0; i < selectedPlaylist.length; i++) {
        final song = selectedPlaylist[i];

        if (song['isDefault'] == true) {
          // For default songs, save order in a separate node
          final defaultOrderRef = FirebaseDatabase.instance.ref(
            'users/${user.uid}/defaultSongOrder/$emotionKey/${song['songKey']}',
          );
          await defaultOrderRef.set({'order': i});
        } else {
          // For user songs, update the existing node
          final songRef = FirebaseDatabase.instance.ref(
            'users/${user.uid}/songs/$emotionKey/${song['songKey']}',
          );
          await songRef.update({'order': i});
        }
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Playlist order saved!')));
    } catch (e) {
      print('Error saving playlist order: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error saving order: $e')));
    } finally {
      setState(() => _isSavingOrder = false);
    }
  }

  void _reorderSongs(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }

      final item = selectedPlaylist.removeAt(oldIndex);
      selectedPlaylist.insert(newIndex, item);

      // Update current track index if needed
      if (oldIndex == _currentTrackIndex) {
        _currentTrackIndex = newIndex;
      } else if (oldIndex < _currentTrackIndex &&
          newIndex >= _currentTrackIndex) {
        _currentTrackIndex -= 1;
      } else if (oldIndex > _currentTrackIndex &&
          newIndex <= _currentTrackIndex) {
        _currentTrackIndex += 1;
      }
    });
    _savePlaylistOrder();
  }

  Future<void> _removeSong(int index) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to remove songs')),
      );
      return;
    }

    final song = selectedPlaylist[index];

    final shouldRemove = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Remove Song'),
            content: Text(
              'Are you sure you want to remove "${song['title']}"?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Remove'),
              ),
            ],
          ),
    );

    if (shouldRemove != true) return;

    try {
      String emotionKey =
          widget.emotion.contains("Happy")
              ? "Happy"
              : widget.emotion.contains("Sad")
              ? "Sad"
              : "Neutral";

      if (song['isDefault'] == true) {
        // For default songs, add to hidden list
        final hiddenRef = FirebaseDatabase.instance.ref(
          'users/${user.uid}/hiddenSongs/$emotionKey/${song['songKey']}',
        );
        await hiddenRef.set(true);
      } else {
        // For user songs, delete normally
        final songRef = FirebaseDatabase.instance.ref(
          'users/${user.uid}/songs/$emotionKey/${song['songKey']}',
        );
        await songRef.remove();
      }

      if (index == _currentTrackIndex) {
        await _audioPlayer.stop();
        setState(() => _isPlaying = false);
      }

      await _fetchPlaylist();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Removed "${song['title']}"')));
    } catch (e, stackTrace) {
      print('Error removing song: $e\n$stackTrace');
    }
  }

  Future<void> _playTrack(int index) async {
    if (index >= 0 && index < selectedPlaylist.length) {
      try {
        _currentTrackIndex = index;
        final source = selectedPlaylist[_currentTrackIndex]["source"]!;
        final isLocal = selectedPlaylist[_currentTrackIndex]["isLocal"] == true;
        final isDefault =
            selectedPlaylist[_currentTrackIndex]["isDefault"] == true;

        print(
          'Attempting to play track $index: $source (isLocal: $isLocal, isDefault: $isDefault)',
        );

        if (isLocal) {
          if (isDefault) {
            // Default songs are assets
            if (await _assetExists(source)) {
              await _audioPlayer.setAsset(source);
            } else {
              throw Exception('Asset not found: $source');
            }
          } else {
            // User-added local files
            if (await _fileExists(source)) {
              await _audioPlayer.setFilePath(source);
            } else {
              throw Exception('Local file not found: $source');
            }
          }
        } else {
          // URL-based songs
          await _audioPlayer.setUrl(source);
        }

        await _audioPlayer.play();
        print(
          'Playing track: ${selectedPlaylist[_currentTrackIndex]["title"]}',
        );
        setState(() {});
      } catch (e, stackTrace) {
        print('Error loading track: $e\n$stackTrace');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading track: $e')));
      }
    } else {
      print(
        'Invalid track index: $index, Playlist length: ${selectedPlaylist.length}',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid track index')));
    }
  }

  void _setupAudioPlayerListeners() {
    _audioPlayer.playerStateStream.listen((state) {
      setState(() {
        _isPlaying = state.playing;
      });

      // Auto-play next song when current song ends
      if (state.processingState == ProcessingState.completed) {
        _playNextSong();
      }
    });
  }

  void _startSearch() {
    setState(() {
      _isSearching = true;
      _filteredPlaylist = selectedPlaylist;
    });
  }

  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _searchQuery = '';
      _filteredPlaylist.clear();
    });
    _searchController.clear();
  }

  void _filterPlaylist(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredPlaylist = selectedPlaylist;
      } else {
        _filteredPlaylist =
            selectedPlaylist.where((song) {
              return song['title']!.toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  song['artist']!.toLowerCase().contains(query.toLowerCase());
            }).toList();
      }
    });
  }

  Future<void> _playSearchedTrack(Map<String, dynamic> song) async {
    final originalIndex = selectedPlaylist.indexOf(song);
    if (originalIndex != -1) {
      await _playTrack(originalIndex);
      _stopSearch();
    }
  }

  Future<void> _playNextSong() async {
    if (_currentTrackIndex < selectedPlaylist.length - 1) {
      await _playTrack(_currentTrackIndex + 1);
    } else {
      // Optionally restart from beginning or stop
      print('Playlist ended');
      setState(() {
        _isPlaying = false;
      });
    }
  }

  Future<void> _playPause() async {
    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
        print('Paused playback');
      } else {
        await _audioPlayer.play();
        print('Resumed playback');
      }
    } catch (e, stackTrace) {
      print('Error in play/pause: $e\n$stackTrace');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Music for ${widget.emotion}",
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        backgroundColor: const Color.fromARGB(0, 0, 0, 0),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF6B46C1), Color(0xFF3B82F6)],
            ),
          ),
        ),
        elevation: 0,
        actions: [
          // Search button
          IconButton(
            onPressed: _startSearch,
            icon: const Icon(Icons.search, size: 28),
            tooltip: 'Search Songs',
          ),
          // Reorder toggle button
          IconButton(
            onPressed: () {
              setState(() {
                if (_isReorderMode) {
                  _isReorderMode = false;
                  _savePlaylistOrder();
                } else {
                  _isReorderMode = true;
                }
              });
            },
            icon: Stack(
              children: [
                Icon(
                  _isReorderMode ? Icons.check : Icons.swap_vert,
                  size: 28,
                  color: _isReorderMode ? Colors.green : Colors.white,
                ),
                if (_isSavingOrder)
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _isReorderMode ? Colors.green : Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: _isReorderMode ? 'Save Order' : 'Reorder Songs',
          ),
          // Account button (keep existing code)
          IconButton(
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;

              if (user == null) {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthPage()),
                );
              }

              if (FirebaseAuth.instance.currentUser != null) {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AccountPage(defaultEmotion: widget.emotion),
                  ),
                );
                _fetchPlaylist();
              }
            },
            icon: const Icon(Icons.account_circle, size: 28),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E40AF), Color(0xFF7C3AED)],
          ),
        ),
        child: Stack(
          children: [
            if (!_isSearching)
              // Existing body content
              _isLoading
                  ? const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  )
                  : selectedPlaylist.isEmpty
                  ? Center(
                    child: Text(
                      'No songs available for ${widget.emotion}',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      // Player container (only show when not in reorder mode)
                      if (!_isReorderMode)
                        Container(
                          padding: const EdgeInsets.all(20),
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFF6B46C1).withOpacity(0.9),
                                Color(0xFF3B82F6).withOpacity(0.9),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withOpacity(0.2),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    const Icon(
                                      Icons.music_note,
                                      size: 80,
                                      color: Colors.white,
                                    ),
                                    if (selectedPlaylist.isNotEmpty &&
                                        selectedPlaylist[_currentTrackIndex]["isLocal"] ==
                                            true)
                                      Positioned(
                                        bottom: 10,
                                        right: 10,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            color: Colors.green,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.storage,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                selectedPlaylist.isNotEmpty
                                    ? selectedPlaylist[_currentTrackIndex]["title"]!
                                    : "",
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                selectedPlaylist.isNotEmpty
                                    ? selectedPlaylist[_currentTrackIndex]["artist"]!
                                    : "",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white.withOpacity(0.8),
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.skip_previous,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                    onPressed:
                                        _currentTrackIndex > 0
                                            ? () => _playTrack(
                                              _currentTrackIndex - 1,
                                            )
                                            : null,
                                  ),
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFF6B6B),
                                          Color(0xFFFF8E53),
                                        ],
                                      ),
                                    ),
                                    child: IconButton(
                                      icon: Icon(
                                        _isPlaying
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                        color: Colors.white,
                                        size: 40,
                                      ),
                                      onPressed: _playPause,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.skip_next,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                    onPressed:
                                        _currentTrackIndex <
                                                selectedPlaylist.length - 1
                                            ? () => _playTrack(
                                              _currentTrackIndex + 1,
                                            )
                                            : null,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              StreamBuilder<Duration>(
                                stream: _audioPlayer.positionStream,
                                builder: (context, snapshot) {
                                  final position =
                                      snapshot.data ?? Duration.zero;
                                  final total =
                                      _audioPlayer.duration ?? Duration.zero;

                                  return Column(
                                    children: [
                                      Slider(
                                        min: 0,
                                        max: total.inSeconds.toDouble(),
                                        value:
                                            position.inSeconds
                                                .clamp(0, total.inSeconds)
                                                .toDouble(),
                                        onChanged: (value) {
                                          _audioPlayer.seek(
                                            Duration(seconds: value.toInt()),
                                          );
                                        },
                                        activeColor: const Color(0xFFFF6B6B),
                                        inactiveColor: Colors.white.withOpacity(
                                          0.3,
                                        ),
                                      ),
                                      Text(
                                        "${position.toString().split('.').first} / ${total.toString().split('.').first}",
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.8),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      // Reorder mode header
                      if (_isReorderMode)
                        Container(
                          padding: const EdgeInsets.all(16),
                          margin: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: Colors.white.withOpacity(0.1),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: Colors.white,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Drag songs to reorder your playlist.',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Playlist
                      Expanded(
                        child:
                            _isReorderMode
                                ? ReorderableListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: selectedPlaylist.length,
                                  onReorder: _reorderSongs,
                                  itemBuilder: (context, index) {
                                    final song = selectedPlaylist[index];
                                    final isDefault = song['isDefault'] == true;

                                    return Card(
                                      key: ValueKey(
                                        '${song['songKey']}_$index',
                                      ),
                                      color:
                                          index == _currentTrackIndex
                                              ? Colors.deepPurple.withOpacity(
                                                0.3,
                                              )
                                              : (isDefault
                                                  ? Colors.white.withOpacity(
                                                    0.05,
                                                  )
                                                  : Colors.white.withOpacity(
                                                    0.1,
                                                  )),
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 8,
                                            ),
                                        leading: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.drag_handle,
                                              color: Colors.white.withOpacity(
                                                0.7,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              width: 50,
                                              height: 50,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white.withOpacity(
                                                  0.2,
                                                ),
                                              ),
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  const Icon(
                                                    Icons.music_note,
                                                    color: Colors.white,
                                                  ),
                                                  if (song["isLocal"] == true)
                                                    Positioned(
                                                      bottom: 2,
                                                      right: 2,
                                                      child: Container(
                                                        width: 12,
                                                        height: 12,
                                                        decoration:
                                                            const BoxDecoration(
                                                              color:
                                                                  Colors.green,
                                                              shape:
                                                                  BoxShape
                                                                      .circle,
                                                            ),
                                                      ),
                                                    ),
                                                  if (isDefault)
                                                    Positioned(
                                                      top: 2,
                                                      left: 2,
                                                      child: Container(
                                                        width: 12,
                                                        height: 12,
                                                        decoration:
                                                            const BoxDecoration(
                                                              color:
                                                                  Colors.orange,
                                                              shape:
                                                                  BoxShape
                                                                      .circle,
                                                            ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        title: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                song["title"]!,
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w500,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            if (index == _currentTrackIndex &&
                                                _isPlaying)
                                              const Icon(
                                                Icons.graphic_eq,
                                                color: Colors.greenAccent,
                                                size: 22,
                                              ),
                                          ],
                                        ),
                                        subtitle: Text(
                                          song["artist"]!,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.white.withOpacity(
                                              0.7,
                                            ),
                                          ),
                                        ),
                                        trailing: Text(
                                          song["duration"]!,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.white.withOpacity(
                                              0.7,
                                            ),
                                          ),
                                        ),
                                        selected: index == _currentTrackIndex,
                                      ),
                                    );
                                  },
                                )
                                : ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: selectedPlaylist.length,
                                  itemBuilder: (context, index) {
                                    final song = selectedPlaylist[index];
                                    final isCurrent =
                                        index == _currentTrackIndex;

                                    return ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                      leading: Container(
                                        width: 50,
                                        height: 50,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color:
                                              isCurrent
                                                  ? Colors.orangeAccent
                                                      .withOpacity(0.4)
                                                  : Colors.white.withOpacity(
                                                    0.2,
                                                  ),
                                        ),
                                        child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            const Icon(
                                              Icons.music_note,
                                              color: Colors.white,
                                            ),
                                            if (song["isLocal"] == true)
                                              Positioned(
                                                bottom: 2,
                                                right: 2,
                                                child: Container(
                                                  width: 12,
                                                  height: 12,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Colors.green,
                                                        shape: BoxShape.circle,
                                                      ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              song["title"]!,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                          if (isCurrent && _isPlaying)
                                            const Icon(
                                              Icons.graphic_eq,
                                              color: Colors.greenAccent,
                                              size: 22,
                                            ),
                                        ],
                                      ),
                                      subtitle: Text(
                                        song["artist"]!,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.white.withOpacity(0.7),
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            song["duration"]!,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Colors.white.withOpacity(
                                                0.7,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: Colors.redAccent,
                                              size: 20,
                                            ),
                                            onPressed: () => _removeSong(index),
                                            tooltip: 'Remove song',
                                          ),
                                        ],
                                      ),
                                      onTap: () => _playTrack(index),
                                      selected: isCurrent,
                                      selectedTileColor: Colors.white
                                          .withOpacity(0.15),
                                    );
                                  },
                                ),
                      ),
                    ],
                  ),

            // Search overlay
            if (_isSearching)
              Container(
                color: Colors.black.withOpacity(0.9),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: 'Search songs...',
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.6),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: Colors.white.withOpacity(0.3),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: Colors.white.withOpacity(0.3),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              onChanged: _filterPlaylist,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: _stopSearch,
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredPlaylist.length,
                        itemBuilder: (context, index) {
                          final song = _filteredPlaylist[index];
                          return ListTile(
                            leading: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withOpacity(0.2),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Icon(
                                    Icons.music_note,
                                    color: Colors.white,
                                  ),
                                  if (song["isLocal"] == true)
                                    Positioned(
                                      bottom: 2,
                                      right: 2,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: const BoxDecoration(
                                          color: Colors.green,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            title: Text(
                              song["title"]!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                            subtitle: Text(
                              song["artist"]!,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                              ),
                            ),
                            trailing: Text(
                              song["duration"]!,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.7),
                              ),
                            ),
                            onTap: () => _playSearchedTrack(song),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
