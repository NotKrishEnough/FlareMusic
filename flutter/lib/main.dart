import 'dart:ui';
import 'dart:async';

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

class FlareShell extends StatefulWidget {
  const FlareShell({super.key});
  @override
  State<FlareShell> createState() => _FlareShellState();
}

class _FlareShellState extends State<FlareShell> {
  int _tab = 0;
  bool _playing = false;
  bool _shuffle = false;
  bool _repeat = false;
  String _nativeArtwork = '';
  int _positionMs = 0;
  int _durationMs = 0;
  Timer? _progressTimer;
  bool _showPlayer = false;
  String _nativeTitle = '';
  String _nativeArtist = '';
  List<Map<Object?, Object?>> _deviceTracks = <Map<Object?, Object?>>[];
  List<Map<Object?, Object?>> _searchResults = [];
  List<Map<Object?, Object?>> _playlists = [];
  List<Map<Object?, Object?>> _playlistTracks = [];
  bool _connected = false;
  bool _busy = false;
  String _error = '';
  String _playlistId = '';
  String _playlistTitle = '';
  final TextEditingController _searchController = TextEditingController();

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
          _playing = state['playing'] == true;
        _shuffle = state['shuffle'] == true;
        _repeat = state['repeat'] == true;
        _nativeArtwork = state['artworkUri']?.toString() ?? '';
          _shuffle = state['shuffle'] == true;
          _repeat = state['repeat'] == true;
          _nativeArtwork = state['artworkUri']?.toString() ?? '';
        _positionMs = (state['positionMs'] as num?)?.toInt() ?? 0;
        _durationMs = (state['durationMs'] as num?)?.toInt() ?? 0;
          _positionMs = (state['positionMs'] as num?)?.toInt() ?? 0;
          _durationMs = (state['durationMs'] as num?)?.toInt() ?? 0;
        });
      }
    });
    _refreshNativeState();
    _progressTimer = Timer.periodic(const Duration(seconds: 1), (_) => _refreshNativeState());
    _loadDeviceLibrary();
    _loadAccount();
  }

  Future<void> _refreshNativeState() async {
    try {
      final state = await _channel.invokeMapMethod<Object?, Object?>('getState');
      if (!mounted || state == null) return;
      setState(() {
        _nativeTitle = state['title']?.toString() ?? '';
        _nativeArtist = state['artist']?.toString() ?? '';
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
      if (mounted) setState(() => _showPlayer = true);
    } on PlatformException {
      if (mounted) setState(() => _error = 'Could not play this track.');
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

  @override
  void dispose() {
    _progressTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _field(Map<Object?, Object?> item, String key, [String fallback = '']) =>
      item[key]?.toString().isNotEmpty == true ? item[key].toString() : fallback;

  Future<void> _disconnectAccount() async {
    try {
      await _channel.invokeMethod('disconnectAccount');
      if (!mounted) return;
      setState(() { _connected = false; _playlists = []; _playlistTracks = []; _playlistId = ''; });
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not disconnect account');
    }
  }

  String _time(int ms) {
    final seconds = (ms ~/ 1000).clamp(0, 1 << 30);
    final minutes = seconds ~/ 60;
    return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _loadAccount() async {
    try {
      final status = await _channel.invokeMapMethod<Object?, Object?>('getAccountStatus');
      if (!mounted) return;
      setState(() => _connected = status?['connected'] == true);
      if (_connected) await _loadPlaylists();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Account status unavailable');
    }
  }

  Future<void> _connectAccount() async {
    setState(() { _busy = true; _error = ''; });
    try {
      final status = await _channel.invokeMapMethod<Object?, Object?>('connectAccount');
      if (!mounted) return;
      setState(() => _connected = status?['connected'] == true);
      if (_connected) await _loadPlaylists();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Sign-in failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadPlaylists() async {
    setState(() { _busy = true; _error = ''; });
    try {
      final rows = await _channel.invokeListMethod<Object?>('getPlaylists');
      if (!mounted) return;
      setState(() => _playlists = (rows ?? []).whereType<Map>().map((e) => Map<Object?, Object?>.from(e)).toList());
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not load playlists');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _searchOnline() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    setState(() { _busy = true; _error = ''; _searchResults = []; });
    try {
      final rows = await _channel.invokeListMethod<Object?>('searchOnline', {'query': query});
      if (!mounted) return;
      setState(() => _searchResults = (rows ?? []).whereType<Map>().map((e) => Map<Object?, Object?>.from(e)).toList());
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Search failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playOnline(Map<Object?, Object?> item) async {
    setState(() { _busy = true; _error = ''; });
    try {
      await _channel.invokeMethod('playOnline', {
        'videoId': _field(item, 'videoId'), 'title': _field(item, 'title'),
        'artist': _field(item, 'artist'), 'thumbnail': _field(item, 'thumbnail')
      });
      await _refreshNativeState();
      if (mounted) setState(() => _showPlayer = true);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Playback failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPlaylist(Map<Object?, Object?> item) async {
    final id = _field(item, 'id');
    if (id.isEmpty) return;
    setState(() { _playlistId = id; _playlistTitle = _field(item, 'title', 'Playlist'); _playlistTracks = []; _busy = true; _error = ''; });
    try {
      final rows = await _channel.invokeListMethod<Object?>('getPlaylistTracks', {'playlistId': id});
      if (!mounted) return;
      setState(() => _playlistTracks = (rows ?? []).whereType<Map>().map((e) => Map<Object?, Object?>.from(e)).toList());
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not open playlist');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _onlineRow(Map<Object?, Object?> item) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
    leading: _artwork(_field(item, 'thumbnail')),
    title: Text(_field(item, 'title', 'Unknown title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    subtitle: Text(_field(item, 'artist', 'YouTube'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 11)),
    trailing: const Icon(CupertinoIcons.play_circle, color: _accent),
    onTap: () => _playOnline(item),
  );

  Widget _artwork(String uri) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(width: 48, height: 48, child: uri.startsWith('http') || uri.startsWith('content:')
      ? Image.network(uri, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _artFallback())
      : _artFallback()),
  );

  Widget _artFallback() => Container(color: _surface, child: const Icon(CupertinoIcons.waveform, color: _accent));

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
          if (_nativeTitle.isNotEmpty && !_showPlayer)
            Positioned(left: 14, right: 14, bottom: 82, child: GestureDetector(
              onTap: () => setState(() => _showPlayer = true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: const Color(0xE51B1B20), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white12)),
                child: Row(children: [
                  const Icon(CupertinoIcons.waveform, color: _accent, size: 25),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_nativeTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    Text(_nativeArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 10)),
                  ])),
                  IconButton(onPressed: () => _command(_playing ? 'pause' : 'play'), icon: Icon(_playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 18)),
                  IconButton(onPressed: () => _command('next'), icon: const Icon(CupertinoIcons.forward_end_fill, size: 18)),
                ]),
              ),
            )),
          if (!_showPlayer)
            Positioned(left: 18, right: 18, bottom: 14, child: _bottomDock()),
        ],
      ),
    );
  }

  Widget _home() => SafeArea(
    child: RefreshIndicator(
      onRefresh: _loadDeviceLibrary,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 150), children: [
        const Text('FLARE MUSIC', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Your sound.', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: _quickAction(CupertinoIcons.search, 'Search music', () => setState(() => _tab = 2))),
          const SizedBox(width: 10),
          Expanded(child: _quickAction(CupertinoIcons.music_note_list, 'Your library', () => setState(() => _tab = 1))),
        ]),
        const SizedBox(height: 26),
        Text('ON THIS DEVICE  •  ${_deviceTracks.length} TRACKS', style: const TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (_deviceTracks.isEmpty)
          const Text('No device music found. Grant audio access and refresh the library.', style: TextStyle(color: _muted))
        else
          ..._deviceTracks.take(30).map(_deviceTrackRow),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error, style: const TextStyle(color: Color(0xFFFF8B82), fontSize: 12))),
      ]),
    ),
  );

  Widget _quickAction(IconData icon, String title, VoidCallback onTap) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(16),
    child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: _accent), const SizedBox(height: 15),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      ])),
  );


  Widget _library() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 145),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_playlistId.isEmpty ? 'Library' : _playlistTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800))),
          if (_playlistId.isNotEmpty) IconButton(onPressed: () => setState(() { _playlistId = ''; _playlistTracks = []; }), icon: const Icon(CupertinoIcons.chevron_left)),
          IconButton(onPressed: _loadDeviceLibrary, icon: const Icon(CupertinoIcons.refresh, color: _accent)),
        ]),
        if (_error.isNotEmpty) Text(_error, style: const TextStyle(color: Color(0xFFFF8B82), fontSize: 12)),
        Expanded(child: _playlistId.isNotEmpty
          ? _busy && _playlistTracks.isEmpty ? const Center(child: CircularProgressIndicator())
            : ListView(children: _playlistTracks.map(_onlineRow).toList())
          : ListView(children: [
              const Text('DEVICE MUSIC', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
              ..._deviceTracks.map(_deviceTrackRow),
              const SizedBox(height: 18),
              Row(children: [
                const Expanded(child: Text('YOUTUBE MUSIC PLAYLISTS', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.6, fontWeight: FontWeight.w800))),
                TextButton(onPressed: _connected ? _loadPlaylists : _connectAccount, child: Text(_connected ? 'Refresh' : 'Connect')),
              ]),
              if (!_connected) const Text('Connect your account to load your saved playlists.', style: TextStyle(color: _muted, fontSize: 12))
              else if (_playlists.isEmpty && !_busy) const Text('No playlists found.', style: TextStyle(color: _muted, fontSize: 12))
              else ..._playlists.map((p) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _artwork(_field(p, 'thumbnail')),
                title: Text(_field(p, 'title', 'Playlist'), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_field(p, 'description', 'YouTube Music playlist'), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                onTap: () => _openPlaylist(p),
              )),
            ])),
      ]),
    ),
  );


  Widget _search() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 145),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Search', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(15)),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchOnline(),
            decoration: InputDecoration(
              hintText: 'Songs, artists, albums',
              hintStyle: const TextStyle(color: _muted),
              prefixIcon: const Icon(CupertinoIcons.search, color: _muted),
              suffixIcon: IconButton(onPressed: _busy ? null : _searchOnline, icon: const Icon(CupertinoIcons.arrow_right_circle_fill, color: _accent)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 2)),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, style: const TextStyle(color: Color(0xFFFF8B82), fontSize: 12))),
        const SizedBox(height: 12),
        Expanded(child: _searchResults.isEmpty
          ? const Center(child: Text('Search YouTube to discover music.', style: TextStyle(color: _muted)))
          : ListView(children: _searchResults.map(_onlineRow).toList())),
      ]),
    ),
  );


  Widget _collection() => SafeArea(
    child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 145), children: [
      const Text('Settings', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
      const SizedBox(height: 22),
      const Text('YOUTUBE MUSIC ACCOUNT', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_connected ? 'Account connected' : 'Not connected', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(_connected ? 'Your playlists are available in Library.' : 'Sign in with the secure in-app web login.', style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: _busy ? null : _connectAccount,
            child: Text(_busy ? 'Please wait…' : (_connected ? 'Reconnect account' : 'Connect account')),
          )),
          if (_connected) Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: _busy ? null : _disconnectAccount,
            icon: const Icon(CupertinoIcons.person_crop_circle_badge_xmark, size: 17),
            label: const Text('Disconnect account'),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF8B82)),
          )),
        ]),
      ),
      const SizedBox(height: 12),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(CupertinoIcons.refresh), title: const Text('Rescan device music'), onTap: _loadDeviceLibrary),
    ]),
  );



  Widget _bottomDock() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: const Color(0xD91B1B20), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .09))),
        child: Row(children: List.generate(4, (i) {
          final icons = [CupertinoIcons.house_fill, CupertinoIcons.music_note_list, CupertinoIcons.search, CupertinoIcons.settings];
          final labels = ['Home', 'Library', 'Search', 'Settings'];
          return Expanded(child: GestureDetector(
            onTap: () => setState(() => _tab = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: _tab == i ? Colors.white.withValues(alpha: .09) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icons[i], size: 18, color: _tab == i ? Colors.white : _muted),
                const SizedBox(height: 3),
                Text(labels[i], style: TextStyle(fontSize: 9, color: _tab == i ? Colors.white : _muted)),
              ]),
            ),
          ));
        })),
      ),
    ),
  );


  Widget _nowPlaying() => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxHeight < 700;
      final artworkSize = (constraints.maxWidth - 44).clamp(220.0, 430.0).toDouble();
      final artworkUri = _nativeArtwork;
      final hasArtwork = artworkUri.startsWith('http') || artworkUri.startsWith('content:');
      return Stack(
        fit: StackFit.expand,
        children: [
          if (hasArtwork)
            Image.network(artworkUri, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.expand()),
          Container(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [const Color(0xFF17151B).withValues(alpha: .88),
                const Color(0xFF09090B).withValues(alpha: .97), _ink],
              stops: const [0, .42, 1]),
          )),
          SafeArea(child: Padding(
            padding: EdgeInsets.fromLTRB(22, compact ? 4 : 10, 22, compact ? 10 : 18),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => setState(() => _showPlayer = false),
                  icon: const Icon(CupertinoIcons.chevron_down, size: 23),
                  style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .07), foregroundColor: Colors.white)),
                const Expanded(child: Column(children: [
                  Text('NOW PLAYING', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 2.4, fontWeight: FontWeight.w800)),
                  SizedBox(height: 3),
                  Text('FLARE MUSIC', style: TextStyle(color: Colors.white38, fontSize: 8, letterSpacing: 2.1, fontWeight: FontWeight.w700)),
                ])),
                IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.ellipsis, size: 23),
                  style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .07), foregroundColor: Colors.white)),
              ]),
              SizedBox(height: compact ? 14 : 24),
              Expanded(child: Center(child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: artworkSize, maxHeight: artworkSize),
                child: AspectRatio(aspectRatio: 1, child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: .48), blurRadius: 36, offset: const Offset(0, 20)),
                    BoxShadow(color: _accent.withValues(alpha: .10), blurRadius: 42, spreadRadius: -8),
                  ]),
                  clipBehavior: Clip.antiAlias,
                  child: hasArtwork
                    ? Image.network(artworkUri, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _largeArtFallback())
                    : _largeArtFallback(),
                )),
              ))),
              SizedBox(height: compact ? 14 : 22),
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_nativeTitle.isEmpty ? 'Nothing playing' : _nativeTitle,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 20 : 23, height: 1.12, fontWeight: FontWeight.w800, letterSpacing: -.45)),
                  const SizedBox(height: 7),
                  Text(_nativeArtist.isEmpty ? 'Choose a track to begin' : _nativeArtist,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 13)),
                ])),
                const SizedBox(width: 12),
                IconButton(onPressed: () {}, icon: const Icon(CupertinoIcons.heart, size: 24), color: Colors.white70),
              ]),
              SizedBox(height: compact ? 8 : 14),
              SliderTheme(data: SliderTheme.of(context).copyWith(trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                inactiveTrackColor: Colors.white24),
                child: Slider(
                  value: _durationMs > 0 ? _positionMs.clamp(0, _durationMs).toDouble() : 0,
                  max: _durationMs > 0 ? _durationMs.toDouble() : 1,
                  onChanged: _durationMs > 0 ? (value) => setState(() => _positionMs = value.toInt()) : null,
                  onChangeEnd: _durationMs > 0 ? (value) => _channel.invokeMethod('seekTo', {'positionMs': value.toInt()}) : null,
                  activeColor: Colors.white,
                )),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(_time(_positionMs), style: const TextStyle(color: Colors.white54, fontSize: 10, fontFeatures: [FontFeature.tabularFigures()])),
                  Text(_time(_durationMs), style: const TextStyle(color: Colors.white54, fontSize: 10, fontFeatures: [FontFeature.tabularFigures()])),
                ])),
              SizedBox(height: compact ? 8 : 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(onPressed: () => _command('toggleShuffle'),
                  icon: Icon(CupertinoIcons.shuffle, color: _shuffle ? _accent : Colors.white60, size: 21)),
                IconButton(onPressed: () => _command('previous'),
                  icon: const Icon(CupertinoIcons.backward_end_fill, size: 27)),
                IconButton.filled(
                  onPressed: () { final next = !_playing; setState(() => _playing = next); _command(next ? 'play' : 'pause'); },
                  icon: Icon(_playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 27),
                  style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _ink,
                    fixedSize: Size(compact ? 62 : 68, compact ? 62 : 68))),
                IconButton(onPressed: () => _command('next'),
                  icon: const Icon(CupertinoIcons.forward_end_fill, size: 27)),
                IconButton(onPressed: () => _command('toggleRepeat'),
                  icon: Icon(CupertinoIcons.repeat, color: _repeat ? _accent : Colors.white60, size: 21)),
              ]),
              SizedBox(height: compact ? 2 : 8),
            ]),
          )),
        ],
      );
    },
  );

  Widget _largeArtFallback() => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF302B3D), Color(0xFF17171B), Color(0xFF4B252B)])),
    child: const Center(child: Icon(CupertinoIcons.waveform, color: Colors.white70, size: 92)),
  );
}
