// Debug-only screen for the Google Messages (RCS) prototype.
// Pairs via cookie-based Gaia flow (no QR -- Google killed that path),
// then streams libgm events into a scrolling list. Does not touch
// ObjectBox or the main chat list.

import 'dart:async';

import 'package:bluebubbles/app/layouts/settings/widgets/settings_widgets.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/src/rust/api/rcs.dart' as rcs;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _PairPhase {
  unknown,
  loggedOut,
  cookieEntry,
  awaitingEmoji,
  showEmoji,
  pairing,
  connected,
  failed,
}

class RcsDebugPanel extends StatefulWidget {
  @override
  State<RcsDebugPanel> createState() => _RcsDebugPanelState();
}

class _RcsDebugPanelState extends OptimizedState<RcsDebugPanel> {
  final TextEditingController _cookieController = TextEditingController();
  final List<rcs.RcsEvent> _events = <rcs.RcsEvent>[];
  StreamSubscription<rcs.RcsEvent>? _eventSub;

  _PairPhase _phase = _PairPhase.unknown;
  String _emoji = '';
  String _statusLine = '';

  @override
  void initState() {
    super.initState();
    _restoreOrPrompt();
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _cookieController.dispose();
    super.dispose();
  }

  Future<void> _restoreOrPrompt() async {
    try {
      final loaded = await rcs.rcsLoadSession(statePath: fs.appDocDir.path);
      if (!mounted) return;
      if (loaded) {
        await _afterPairOrRestore();
      } else {
        setState(() {
          _phase = _PairPhase.loggedOut;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Failed to restore session: $e';
      });
    }
  }

  Future<void> _afterPairOrRestore() async {
    setState(() {
      _phase = _PairPhase.pairing;
      _statusLine = 'Connecting...';
    });
    try {
      await rcs.rcsConnect();
      _startEventStream();
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.connected;
        _statusLine = 'Connected.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Connect failed: $e';
      });
    }
  }

  void _startEventStream() {
    _eventSub?.cancel();
    _eventSub = rcs.rcsEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        _events.insert(0, event);
        if (_events.length > 200) _events.removeRange(200, _events.length);
      });
    });
  }

  Future<void> _beginPair() async {
    final raw = _cookieController.text.trim();
    if (raw.isEmpty) {
      showSnackbar('No cookies', 'Paste a Cookie header value first.');
      return;
    }
    setState(() {
      _phase = _PairPhase.awaitingEmoji;
      _statusLine = 'Talking to Google...';
    });
    try {
      await rcs.rcsStartGaiaPairing(cookies: raw);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Pairing failed to start: $e';
      });
      return;
    }
    _pumpPairingLoop();
  }

  Future<void> _pumpPairingLoop() async {
    // Spin polling pair-flow events until we get a terminal result.
    while (mounted &&
        (_phase == _PairPhase.awaitingEmoji ||
            _phase == _PairPhase.showEmoji)) {
      final event = await rcs.rcsPollPairingEvent(timeoutMs: 5000);
      if (!mounted) return;
      if (event is rcs.RcsPairingEvent_Emoji) {
        setState(() {
          _phase = _PairPhase.showEmoji;
          _emoji = event.field0;
          _statusLine =
              'Open Google Messages on your phone and tap the matching emoji.';
        });
      } else if (event is rcs.RcsPairingEvent_Success) {
        try {
          await rcs.rcsSaveSession(statePath: fs.appDocDir.path);
        } catch (_) {
          // Non-fatal for prototype.
        }
        await _afterPairOrRestore();
        return;
      } else if (event is rcs.RcsPairingEvent_Error) {
        setState(() {
          _phase = _PairPhase.failed;
          _statusLine = 'Pairing failed: ${event.field0}';
        });
        return;
      }
      // Timeout / None -> keep polling.
    }
  }

  Future<void> _logout() async {
    _eventSub?.cancel();
    _eventSub = null;
    try {
      await rcs.rcsLogout();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _events.clear();
      _emoji = '';
      _statusLine = '';
      _phase = _PairPhase.loggedOut;
      _cookieController.clear();
    });
  }

  // ---- UI ------------------------------------------------------------------

  Widget _statusCard() {
    if (_statusLine.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Text(_statusLine, style: context.theme.textTheme.bodyMedium),
    );
  }

  Widget _cookieEntry() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Paste your Google account cookies for messages.google.com.\n'
            'Format: name=value; name=value; ...\n'
            'Required: SID, HSID, SSID, OSID, APISID, SAPISID '
            '(and __Secure-1PSIDTS if present).',
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cookieController,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'SID=...; HSID=...; SSID=...',
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _beginPair,
            child: const Text('Pair with Google'),
          ),
        ],
      ),
    );
  }

  Widget _emojiCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
      child: Column(
        children: [
          Text(_emoji,
              style: const TextStyle(fontSize: 96)),
          const SizedBox(height: 12),
          Text(
            'Open Google Messages on your phone and tap the matching emoji to '
            'confirm pairing.',
            textAlign: TextAlign.center,
            style: context.theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _eventTile(rcs.RcsEvent ev) {
    final subtitle = StringBuffer();
    if (ev.text != null && ev.text!.isNotEmpty) {
      subtitle.writeln(ev.text!);
    }
    if (ev.conversationId != null) {
      subtitle.writeln('conv=${ev.conversationId}');
    }
    if (ev.participantId != null) {
      subtitle.writeln('from=${ev.participantId}');
    }
    if (ev.error != null) {
      subtitle.writeln('error=${ev.error}');
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: ListTile(
        title: Text(ev.kind, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle.toString().trim()),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: ev.rawJson));
          showSnackbar('Copied', 'Raw event JSON copied to clipboard.');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      _statusCard(),
      switch (_phase) {
        _PairPhase.unknown =>
          const Padding(padding: EdgeInsets.all(24.0), child: Center(child: CircularProgressIndicator())),
        _PairPhase.loggedOut => _cookieEntry(),
        _PairPhase.cookieEntry => _cookieEntry(),
        _PairPhase.awaitingEmoji => const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        _PairPhase.showEmoji => _emojiCard(),
        _PairPhase.pairing => const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        _PairPhase.failed => Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                ElevatedButton(
                  onPressed: _logout,
                  child: const Text('Reset'),
                ),
              ],
            ),
          ),
        _PairPhase.connected => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Events: ${_events.length}',
                    style: context.theme.textTheme.bodyMedium),
                TextButton.icon(
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  onPressed: _logout,
                ),
              ],
            ),
          ),
      },
      if (_phase == _PairPhase.connected)
        for (final ev in _events) _eventTile(ev),
    ];

    return SettingsScaffold(
      title: 'RCS Debug (Google Messages)',
      initialHeader: 'Prototype',
      iosSubtitle: iosSubtitle,
      materialSubtitle: materialSubtitle,
      tileColor: tileColor,
      headerColor: headerColor,
      bodySlivers: [
        SliverList(delegate: SliverChildListDelegate(children)),
      ],
    );
  }
}
