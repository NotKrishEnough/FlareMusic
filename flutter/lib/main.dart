import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _ink = Color(0xFF09090B);
const _surface = Color(0xFF17171B);
const _muted = Color(0xFF96969F);
const _accent = Color(0xFFFF5B55);
const _channel = MethodChannel('com.xin.flaremusic/player');

void main() => runApp(const FlareApp());

class FlareApp extends StatelessWidget {
  const FlareApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: _ink,
          colorScheme: const ColorScheme.dark(
            surface: _ink,
            primary: _accent,
            secondary: Color(0xFFFF9A78),
          ),
          useMaterial3: true,
          fontFamily: 'Roboto',
        ),
        home: const FlareShell(),
      );
}

class Track {
  const Track(this.title, this.artist, this.colors, {this.duration = '3:42'});
  final String title;
  final String artist;
  final List<Color> colors;
  final String duration;
}

const tracks = <Track>[
  Track('Midnight City', 'M83', [Color(0xFF172B65), Color(0xFFEC6D75)]),
  Track('The Less I Know The Better', 'Tame Impala', [Color(0xFFCB5A32), Color(0xFF2A174A)]),
  Track('After Dark', 'Mr.Kitty', [Color(0xFF152B3C), Color(0xFF8A477D)]),
  Track('505', 'Arctic Monkeys', [Color(0xFFB06B3C), Color(0xFF29212B)]),
];

class FlareShell extends StatefulWidget {
  const FlareShell({super.key});
  @override
  State<FlareShell> createState() => _FlareShellState();
}

class _FlareShellState extends State<FlareShell> {
  int _tab = 0;
  int _current = 0;
  bool _playing = false;
  bool _showPlayer = false;
  String _nativeTitle = '';
  String _nativeArtist = '';
  bool _nativeHasMedia = false;
  List<Map<Object?, Object?>> _deviceTracks = <Map<Object?, Object?>>[];

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'playerState' && call.arguments is Map) {
        final state = Map<Object?, Object?>.from(call.arguments as Map);
        if (!mounted) return;
        setState(() {
          _nativeTitle = state['title']?.toString() ?? '';
          _nativeArtist = state['artist']?.toString() ?? '';
          _nativeHasMedia = state['hasMedia'] == true;
          _playing = state['playing'] == true;
        });
      }
    });
    _refreshNativeState();
    _loadDeviceLibrary();
  }

  Future<void> _refreshNativeState() async {
    try {
      final state = await _channel.invokeMapMethod<Object?, Object?>('getState');
      if (!mounted || state == null) return;
      setState(() {
        _nativeTitle = state['title']?.toString() ?? '';
        _nativeArtist = state['artist']?.toString() ?? '';
        _nativeHasMedia = state['hasMedia'] == true;
        _playing = state['playing'] == true;
      });
    } on PlatformException {
      // Keep the UI available when opened in standalone preview mode.
    } on MissingPluginException {
      // The Android host supplies this channel in the installed app.
    }
  }

  Future<void> _loadDeviceLibrary() async {
    try {
      final rows = await _channel.invokeListMethod<Object?>('getLibrary');
      if (!mounted || rows == null) return;
      setState(() => _deviceTracks = rows.whereType<Map>().map((row) => Map<Object?, Object?>.from(row)).toList());
    } on PlatformException {
      // Permission may still be pending; refresh the Library tab after granting it.
    } on MissingPluginException {
      // Standalone Flutter preview has no Android MediaStore host.
    }
  }

  Future<void> _playDeviceTrack(Map<Object?, Object?> track) async {
    final uri = track['uri']?.toString();
    if (uri == null) return;
    try {
      await _channel.invokeMethod('playLocal', {'uri': uri, 'title': track['title'], 'artist': track['artist'], 'album': track['album']});
      await _refreshNativeState();
    } on PlatformException {
      // Keep the library available if the media session is unavailable.
    }
  }

  Widget _deviceTrackRow(Map<Object?, Object?> track) => GestureDetector(
        onTap: () => _playDeviceTrack(track),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: const LinearGradient(colors: [Color(0xFF403B59), Color(0xFFB45B58)])), child: const Icon(CupertinoIcons.waveform, color: Colors.white70)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(track['title']?.toString() ?? 'Unknown title', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Text(track['artist']?.toString() ?? 'Unknown artist', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 11)),
          ])),
          const Icon(CupertinoIcons.play_circle, color: _muted, size: 23)
        ])),
      );
  Future<void> _command(String method) async {
    try {
      await _channel.invokeMethod(method);
    } on PlatformException {
      // UI remains usable while the native bridge is being connected.
    } on MissingPluginException {
      // Flutter preview mode.
    }
  }

  void _playTrack(int index) {
    setState(() {
      _current = index;
      _playing = true;
    });
    _command('play');
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _home(),
      _library(),
      _search(),
      _collection(),
    ];
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: pages[_tab]),
          if (_showPlayer) Positioned.fill(child: _nowPlaying()),
          Positioned(
              left: 18,
              right: 18,
              bottom: 14,
              child: _bottomDock(),
            ),
        ],
      ),
    );
  }

  Widget _home() => SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('MONDAY, 28 DECEMBER', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
                          SizedBox(height: 7),
                          Text('Listen now.', style: TextStyle(fontSize: 34, height: 1, fontWeight: FontWeight.w800, letterSpacing: -1.4)),
                        ],
                      ),
                    ),
                    _avatar(),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverToBoxAdapter(child: _featured()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 30, 22, 14),
              sliver: SliverToBoxAdapter(child: _sectionTitle('Made for your mood', 'SEE ALL')),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 174,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: tracks.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 13),
                  itemBuilder: (_, i) => SizedBox(
                    width: 132,
                    child: GestureDetector(
                      onTap: () => _playTrack(i),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _art(tracks[i], radius: 17)),
                          const SizedBox(height: 9),
                          Text(tracks[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          Text(tracks[i].artist, style: const TextStyle(color: _muted, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 29, 22, 12),
              sliver: SliverToBoxAdapter(child: _sectionTitle('Recently played', 'HISTORY')),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 150),
              sliver: SliverList.separated(
                itemCount: tracks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _trackRow(tracks[i], i),
              ),
            ),
          ],
        ),
      );

  Widget _library() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 150),
          child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your Library', style: TextStyle(fontSize: 33, fontWeight: FontWeight.w800, letterSpacing: -1.2)),
            const SizedBox(height: 6),
            Text('${_deviceTracks.length} songs on this device', style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 14),
            if (_deviceTracks.isNotEmpty) ..._deviceTracks.take(40).map(_deviceTrackRow),
            if (_deviceTracks.isEmpty) GestureDetector(onTap: _loadDeviceLibrary, child: Container(width: double.infinity, padding: const EdgeInsets.all(16), margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16)), child: const Text('Allow audio access or tap to scan your device music.', style: TextStyle(color: _muted, fontSize: 12))),),
            const SizedBox(height: 20),
            GestureDetector(onTap: () => _channel.invokeMethod('openLegacy'), child: Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 18), padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: Colors.white12)), child: const Row(children: [Icon(CupertinoIcons.music_note_list, color: _accent), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Open full music library', style: TextStyle(fontWeight: FontWeight.w700)), SizedBox(height: 3), Text('Device songs, YouTube Music playlists and account', style: TextStyle(color: _muted, fontSize: 11))])), Icon(CupertinoIcons.arrow_up_right, color: _muted, size: 17)]))),
            Wrap(spacing: 9, children: ['Playlists', 'Artists', 'Albums', 'Songs'].map((e) => _filterChip(e)).toList()),
            const SizedBox(height: 24),
            _libraryTile(CupertinoIcons.music_note_list, 'Playlists', 'Your saved collections'),
            _libraryTile(CupertinoIcons.person_2, 'Artists', 'Artists you follow'),
            _libraryTile(CupertinoIcons.square_stack, 'Albums', 'Your album collection'),
            _libraryTile(CupertinoIcons.music_note, 'Songs', 'All your music'),
            _libraryTile(CupertinoIcons.arrow_down_circle, 'Downloaded', 'Available offline'),
          ])),
        ),
      );

  Widget _search() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 150),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Search', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
            const SizedBox(height: 22),
            Container(
              decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16)),
              child: const TextField(
                decoration: InputDecoration(
                  hintText: 'Artists, songs, albums',
                  hintStyle: TextStyle(color: _muted),
                  prefixIcon: Icon(CupertinoIcons.search, color: _muted),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 17),
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Text('BROWSE CATEGORIES', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.8, fontWeight: FontWeight.w700)),
            const SizedBox(height: 15),
            Expanded(child: GridView.count(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.55, children: const [
              _CategoryCard('Essentials', Color(0xFF6B55C8), Color(0xFFB56A9E)),
              _CategoryCard('Chill', Color(0xFF236A70), Color(0xFF78A69A)),
              _CategoryCard('Focus', Color(0xFF344E78), Color(0xFF7896C0)),
              _CategoryCard('Electronic', Color(0xFF9A452F), Color(0xFFE18A52)),
            ])),
          ]),
        ),
      );

  Widget _collection() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 150),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('For you', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Your music, your way.', style: TextStyle(color: _muted)),
            const SizedBox(height: 28),
            _libraryTile(CupertinoIcons.heart, 'Loved songs', 'Your favourites'),
            _libraryTile(CupertinoIcons.clock, 'Recently played', 'Pick up where you left off'),
            _libraryTile(CupertinoIcons.waveform, 'Listening history', 'Your recent listening'),
            _libraryTile(CupertinoIcons.gearshape, 'Settings', 'Personalise your experience'),
          ]),
        ),
      );

  Widget _featured() => GestureDetector(
        onTap: () => _playTrack(0),
        child: Container(
          height: 360,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(27), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF5B284E), Color(0xFF171B39), Color(0xFF101014)])),
          child: Stack(children: [
            Positioned(right: -38, top: 24, child: Transform.rotate(angle: -.13, child: Container(width: 260, height: 260, decoration: BoxDecoration(borderRadius: BorderRadius.circular(35), gradient: const LinearGradient(colors: [Color(0xFFFFA17A), Color(0xFF8D3D75), Color(0xFF202A60)]), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.3), blurRadius: 45)])))),
            Positioned(left: 22, bottom: 23, right: 22, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withOpacity(.13), borderRadius: BorderRadius.circular(30)), child: const Text('FLARE EXCLUSIVE MIX', style: TextStyle(fontSize: 9, letterSpacing: 1.7, fontWeight: FontWeight.w800))),
              const SizedBox(height: 12),
              const Text('A little\\nmore feeling.', style: TextStyle(fontSize: 36, height: 1.02, letterSpacing: -1.4, fontWeight: FontWeight.w800)),
              const SizedBox(height: 9),
              const Text('A collection for wherever the night takes you.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 17),
              Row(children: [
                const Icon(CupertinoIcons.play_fill, size: 13),
                const SizedBox(width: 8),
                const Text('PLAY MIX', style: TextStyle(fontSize: 10, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
                const Spacer(),
                const Icon(CupertinoIcons.ellipsis, size: 22),
              ]),
            ])),
          ]),
        ),
      );

  Widget _bottomDock() => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(color: const Color(0xDD202024), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white.withOpacity(.10))),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (true)
                GestureDetector(
                  onTap: () => setState(() => _showPlayer = true),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 1, 5, 9),
                    child: Row(children: [
                      _art(tracks[_current], size: 38, radius: 8),
                      const SizedBox(width: 11),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_nativeTitle.isNotEmpty ? _nativeTitle : tracks[_current].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        Text(_nativeArtist.isNotEmpty ? _nativeArtist : tracks[_current].artist, style: const TextStyle(color: _muted, fontSize: 10)),
                      ])),
                      IconButton(onPressed: () { setState(() => _playing = !_playing); _command(_playing ? 'play' : 'pause'); }, icon: Icon(_playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 19)),
                      IconButton(onPressed: () { setState(() => _current = (_current + 1) % tracks.length); _command('next'); }, icon: const Icon(CupertinoIcons.forward_end_fill, size: 19)),
                    ]),
                  ),
                ),
              Row(children: List.generate(4, (i) {
                final icons = [CupertinoIcons.house_fill, CupertinoIcons.music_note_list, CupertinoIcons.search, CupertinoIcons.person_crop_circle];
                final labels = ['Listen', 'Library', 'Search', 'For You'];
                return Expanded(child: GestureDetector(
                  onTap: () => setState(() => _tab = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(color: _tab == i ? Colors.white.withOpacity(.10) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icons[i], size: 19, color: _tab == i ? Colors.white : _muted),
                      const SizedBox(height: 4),
                      Text(labels[i], style: TextStyle(fontSize: 9, fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500, color: _tab == i ? Colors.white : _muted)),
                    ]),
                  ),
                ));
              })),
            ]),
          ),
        ),
      );

  Widget _nowPlaying() => Container(
        color: _ink,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(() => _showPlayer = false),
                      icon: const Icon(CupertinoIcons.chevron_down, size: 23),
                    ),
                    const Expanded(
                      child: Column(children: [
                        Text('NOW PLAYING', style: TextStyle(fontSize: 9, letterSpacing: 2, color: _muted, fontWeight: FontWeight.w800)),
                        SizedBox(height: 3),
                        Text('From your library', style: TextStyle(fontSize: 11, color: Colors.white70)),
                      ]),
                    ),
                    IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.ellipsis, size: 22)),
                  ],
                ),
                const Spacer(),
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: tracks[_current].colors,
                      ),
                      boxShadow: [BoxShadow(color: tracks[_current].colors.first.withOpacity(.28), blurRadius: 55, spreadRadius: 2)],
                    ),
                    child: Center(child: Icon(CupertinoIcons.waveform, size: 110, color: Colors.white.withOpacity(.82))),
                  ),
                ),
                const Spacer(),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_nativeTitle.isNotEmpty ? _nativeTitle : tracks[_current].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -.6)),
                    const SizedBox(height: 5),
                    Text(_nativeArtist.isNotEmpty ? _nativeArtist : tracks[_current].artist, style: const TextStyle(color: _muted, fontSize: 14)),
                  ])),
                  IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.heart, color: Colors.white70, size: 23)),
                ]),
                const SizedBox(height: 20),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                    overlayShape: SliderComponentShape.noOverlay,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                  ),
                  child: Slider(value: .38, onChanged: (_) {}),
                ),
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('1:24', style: TextStyle(color: _muted, fontSize: 10)),
                  Text('3:42', style: TextStyle(color: _muted, fontSize: 10)),
                ]),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.shuffle, color: _muted, size: 21)),
                  IconButton(onPressed: () { setState(() => _current = (_current - 1 + tracks.length) % tracks.length); _command('previous'); }, icon: const Icon(CupertinoIcons.backward_end_fill, size: 28)),
                  GestureDetector(
                    onTap: () {
                      setState(() => _playing = !_playing);
                      _command(_playing ? 'play' : 'pause');
                    },
                    child: Container(
                      width: 68, height: 68,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(_playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: _ink, size: 27),
                    ),
                  ),
                  IconButton(onPressed: () { setState(() => _current = (_current + 1) % tracks.length); _command('next'); }, icon: const Icon(CupertinoIcons.forward_end_fill, size: 28)),
                  IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.list_bullet, color: _muted, size: 21)),
                ]),
                const SizedBox(height: 20),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [
                  Icon(CupertinoIcons.airplayaudio, color: _muted, size: 19),
                  Icon(CupertinoIcons.quote_bubble, color: _muted, size: 19),
                  Icon(CupertinoIcons.list_bullet_below_rectangle, color: _muted, size: 19),
                ]),
              ],
            ),
          ),
        ),
      );

  Widget _trackRow(Track track, int index) => GestureDetector(
        onTap: () => _playTrack(index),
        child: Row(children: [
          _art(track, size: 52, radius: 11),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Text(track.artist, style: const TextStyle(color: _muted, fontSize: 11)),
          ])),
          const Icon(CupertinoIcons.ellipsis, color: _muted),
        ]),
      );

  Widget _art(Track track, {double size = 100, double? radius}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius ?? 15),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: track.colors),
        ),
        child: Center(child: Icon(CupertinoIcons.waveform, color: Colors.white.withOpacity(.8), size: size * .38)),
      );

  Widget _avatar() => Container(width: 42, height: 42, decoration: BoxDecoration(shape: BoxShape.circle, color: _surface, border: Border.all(color: Colors.white12)), child: const Icon(CupertinoIcons.person_fill, size: 18, color: Colors.white70));

  Widget _sectionTitle(String title, String action) => Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.5))),
        Text(action, style: const TextStyle(color: _accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
      ]);

  Widget _filterChip(String label) => Container(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9), decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(30)), child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)));

  Widget _libraryTile(IconData icon, String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 19),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: Colors.white70, size: 20)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11)),
          ])),
          const Icon(CupertinoIcons.chevron_right, color: _muted, size: 16),
        ]),
      );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard(this.title, this.a, this.b);
  final String title;
  final Color a;
  final Color b;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b])),
        padding: const EdgeInsets.all(15),
        alignment: Alignment.bottomLeft,
        child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );
}
