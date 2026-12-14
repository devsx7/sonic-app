import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

const Color neonGreen = Color(0xFF39FF14);
const Color darkGrey = Color(0xFF121212);
const Color cardGrey = Color(0xFF1E1E1E);
const String jamendoId = 'c64b659c';

// ---------- Song data ----------
class Song {
  final String id;
  final String title;
  final String artist;
  final String image;
  final String url;

  Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.image,
    required this.url,
  });

  factory Song.fromJson(Map<String, dynamic> j) {
    return Song(
      id: j['id'].toString(),
      title: (j['name'] ?? '').toString(),
      artist: (j['artist_name'] ?? '').toString(),
      image: (j['image'] ?? '').toString(),
      url: (j['audio'] ?? '').toString(),
    );
  }
}

Future<List<Song>> fetchSongs({String query = ''}) async {
  final Map<String, String> params = {
    'client_id': jamendoId,
    'format': 'json',
    'limit': '30',
    'imagesize': '300',
    'audioformat': 'mp32',
  };
  if (query.isEmpty) {
    params['order'] = 'popularity_week';
  } else {
    params['search'] = query;
  }
  final uri = Uri.https('api.jamendo.com', '/v3.0/tracks/', params);
  final res = await http.get(uri);
  if (res.statusCode != 200) {
    throw Exception('Server error');
  }
  final data = jsonDecode(res.body);
  final List results = data['results'] as List;
  return results
      .map((e) => Song.fromJson(e as Map<String, dynamic>))
      .where((s) => s.url.isNotEmpty)
      .toList();
}

// ---------- Player ----------
final AudioPlayer player = AudioPlayer();
final ValueNotifier<Song?> currentSong = ValueNotifier<Song?>(null);
List<Song> queue = [];
int queueIndex = 0;

Future<void> playSong(List<Song> list, int i) async {
  queue = list;
  queueIndex = i;
  currentSong.value = list[i];
  try {
    await player.setUrl(list[i].url);
    player.play();
  } catch (e) {
    debugPrint('Play error: $e');
  }
}

Future<void> playNext() async {
  if (queue.isEmpty) return;
  await playSong(queue, (queueIndex + 1) % queue.length);
}

// ---------- App ----------
void main() {
  runApp(const SonicApp());
}

class SonicApp extends StatelessWidget {
  const SonicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SONIC',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkGrey,
        colorScheme: const ColorScheme.dark(primary: neonGreen),
      ),
      home: const MainScreen(),
    );
  }
}

Widget cover(String url, double size) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        color: const Color(0xFF2A2A2A),
        child: const Icon(Icons.music_note, color: neonGreen),
      ),
    ),
  );
}

Widget songsFuture(Future<List<Song>> future) {
  return FutureBuilder<List<Song>>(
    future: future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Center(
            child: CircularProgressIndicator(color: neonGreen));
      }
      if (snap.hasError) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Could not load songs. Please check your internet.',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      final songs = snap.data ?? [];
      if (songs.isEmpty) {
        return const Center(child: Text('No songs found'));
      }
      return ListView.builder(
        itemCount: songs.length,
        itemBuilder: (context, i) {
          final s = songs[i];
          return ListTile(
            leading: cover(s.image, 52),
            title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle:
                Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => playSong(songs, i),
          );
        },
      );
    },
  );
}

// ---------- Screens ----------
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<List<Song>> _future = fetchSongs();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Trending this week',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(child: songsFuture(_future)),
      ],
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  Future<List<Song>>? _future;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search songs, artists, albums',
              prefixIcon: const Icon(Icons.search, color: neonGreen),
              filled: true,
              fillColor: cardGrey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
            onSubmitted: (q) {
              final text = q.trim();
              if (text.isEmpty) return;
              setState(() => _future = fetchSongs(query: text));
            },
          ),
        ),
        Expanded(
          child: _future == null
              ? const Center(child: Text('Type a name and press search'))
              : songsFuture(_future!),
        ),
      ],
    );
  }
}

class PlaceholderPage extends StatelessWidget {
  final String name;
  const PlaceholderPage(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$name - coming soon', style: const TextStyle(fontSize: 20)),
    );
  }
}

// ---------- Mini player ----------
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Song?>(
      valueListenable: currentSong,
      builder: (context, song, _) {
        if (song == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cardGrey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x6639FF14)),
          ),
          child: Row(
            children: [
              cover(song.image, 48),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
              StreamBuilder<PlayerState>(
                stream: player.playerStateStream,
                builder: (context, snap) {
                  final st = snap.data;
                  final playing = st?.playing ?? false;
                  final state = st?.processingState;
                  final loading = state == ProcessingState.loading ||
                      state == ProcessingState.buffering;
                  if (loading) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            color: neonGreen, strokeWidth: 3),
                      ),
                    );
                  }
                  return IconButton(
                    iconSize: 40,
                    color: neonGreen,
                    icon: Icon(playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled),
                    onPressed: playing ? player.pause : player.play,
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.skip_next),
                onPressed: playNext,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------- Main screen ----------
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) {
        playNext();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: darkGrey,
        title: const Text(
          'SONIC',
          style: TextStyle(
            color: neonGreen,
            fontWeight: FontWeight.bold,
            letterSpacing: 4,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const [
                HomePage(),
                SearchPage(),
                PlaceholderPage('Library'),
                PlaceholderPage('Profile'),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: cardGrey,
        indicatorColor: neonGreen,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
              icon: Icon(Icons.library_music), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
